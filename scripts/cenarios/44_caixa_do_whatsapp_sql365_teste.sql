-- Teste do sql/365 (DEC-602): a caixa do WhatsApp com o texto novo. Num banco LOCAL (o banco-modelo dos cenários serve); tudo é
-- desfeito no fim, e os nomes e telefones são inventados.
-- Confere: cada versão tem o seu texto, e sem versão vale o de antes; o evento à Maria leva a versão do texto que cada pessoa viu (o novo e o de antes).
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/44_caixa_do_whatsapp_sql365_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
UPDATE central_config SET valor = 'ficha.iniciada,formulario.enviado,mini_teste.concluido' WHERE chave = 'maria_eventos';
INSERT INTO central_config (chave, valor) SELECT 'maria_eventos', 'ficha.iniciada,formulario.enviado,mini_teste.concluido'
 WHERE NOT EXISTS (SELECT 1 FROM central_config WHERE chave = 'maria_eventos');
CREATE TEMP TABLE t(quem text, aceite boolean, texto text, versao text);
INSERT INTO t VALUES
  ('novo', true, 'Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pelo atendimento automático dela.', '2027-01-v2'),
  ('antes', true, 'Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pela assistente virtual dela.', '2026-12-v1');

SELECT pg_temp.ok(rx_aceite_texto(versao) = texto AND rx_aceite_versao(texto) = versao, 'a versão e o texto se correspondem: ' || quem) FROM t;
SELECT pg_temp.ok(rx_aceite_texto(NULL) = (SELECT texto FROM t WHERE quem = 'antes') AND rx_aceite_texto('2099-01-v9') = rx_aceite_texto(NULL), 'sem versão, ou com uma que não existe, o texto de antes');

INSERT INTO pedidos_demonstracao (nome, clinica, email, telefone, aceite_whatsapp, aceite_whatsapp_em, aceite_whatsapp_texto)
SELECT 'Pessoa Inventada', 'Clínica Teste', quem || '@exemplo.com.br', '4890000000' || row_number() OVER (), aceite, now(), texto FROM t;
INSERT INTO cadastro (cliente_id, status, email, telefone, representante_nome, interna, aceite_whatsapp, aceite_whatsapp_em, aceite_whatsapp_texto)
SELECT 'CLI-X-' || quem, 'Lead sem aceite', quem || '@exemplo.com.br', '554890000001' || row_number() OVER (), 'Pessoa Inventada', '', 'SIM', '2027-01-02 10:00:00', texto FROM t;
INSERT INTO mini_teste (telefone, clinica, especialidade, aceite_whatsapp, aceite_whatsapp_em, aceite_whatsapp_texto)
SELECT '554890000002' || row_number() OVER (), 'Clínica Teste', 'pediatria', true, now(), texto FROM t;

DELETE FROM maria_saida;
SELECT rx_maria_evento('formulario.enviado', id::text) FROM pedidos_demonstracao WHERE email IN ('novo@exemplo.com.br', 'antes@exemplo.com.br');
SELECT rx_maria_evento('ficha.iniciada', cliente_id) FROM cadastro WHERE cliente_id LIKE 'CLI-X-%';
SELECT rx_maria_evento('mini_teste.concluido', id::text) FROM mini_teste WHERE telefone LIKE '554890000002%';

SELECT pg_temp.ok((SELECT corpo->'consentimento'->>'texto_versao' = t.versao FROM maria_saida s JOIN pedidos_demonstracao d ON d.id::text = s.corpo->>'ref_externa' WHERE s.tipo = 'formulario.enviado' AND d.aceite_whatsapp_texto = t.texto), 'pedido de demonstração, o texto ' || quem) FROM t;
SELECT pg_temp.ok((SELECT corpo->'consentimento'->>'texto_versao' = t.versao FROM maria_saida s WHERE s.tipo = 'ficha.iniciada' AND s.corpo->>'ref_externa' = 'CLI-X-' || t.quem), 'cadastro, o texto ' || quem) FROM t;
SELECT pg_temp.ok((SELECT corpo->'consentimento'->>'texto_versao' = t.versao FROM maria_saida s JOIN mini_teste m ON m.id::text = s.corpo->>'ref_externa' WHERE s.tipo = 'mini_teste.concluido' AND m.aceite_whatsapp_texto = t.texto), 'teste ao vivo, o texto ' || quem) FROM t;
ROLLBACK;
