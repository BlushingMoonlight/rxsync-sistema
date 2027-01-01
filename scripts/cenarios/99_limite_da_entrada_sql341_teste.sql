-- Teste do sql/341 (DEC-573): o limite da entrada segue quem tenta. Dados inventados; tudo volta atrás no fim.
-- Uso: psql -v ON_ERROR_STOP=1 -d <cópia do banco-modelo> -f scripts/cenarios/99_limite_da_entrada_sql341_teste.sql
BEGIN;
CREATE FUNCTION pg_temp.ok(c boolean, o text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN IF c IS NOT TRUE THEN RAISE EXCEPTION 'FALHOU: %', o; END IF; RAISE NOTICE '✓ %', o; END $$;
CREATE FUNCTION pg_temp.pede(acao text, ip text, senha text DEFAULT '') RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_painel_preparar(acao, jsonb_build_object('email', 'dona@exemplo.com', 'senha', senha), ip, 'teste') $$;
-- o relógio anda: o que já foi pedido fica 61 minutos mais velho
CREATE FUNCTION pg_temp.passa_hora() RETURNS void LANGUAGE sql AS $$ UPDATE painel_registro SET quando = quando - interval '61 minutes' $$;
INSERT INTO cadastro (cliente_id, plano, ativo, email, chave_interna, status, nome_exibicao) VALUES ('CLI-341', 'Gestão', 'SIM', 'dona@exemplo.com', 'chave-de-teste-341', 'Ativo', 'Clínica Exemplo');
INSERT INTO painel_usuarios (cliente_id, email, papel, senha_hash) VALUES ('CLI-341', 'dona@exemplo.com', 'dono', crypt('senha-de-teste-123', gen_salt('bf', 4)));
SELECT id AS dona FROM painel_usuarios WHERE cliente_id = 'CLI-341' \gset
DO $$
DECLARE r jsonb; d1 text; c1 text; i int;
BEGIN
  r := pg_temp.pede('entrar_email', '10.0.0.1'); d1 := r->>'desafio'; c1 := substring(r::text from 'painel: (\d{6})');
  PERFORM pg_temp.ok(d1 IS NOT NULL AND c1 IS NOT NULL, 'a dona pede o código e recebe');
  PERFORM pg_temp.ok(pg_temp.pede('entrar_email', '10.0.0.1')->'resposta'->>'mensagem' LIKE 'Espere 1 minuto%', 'a mesma rede espera 1 minuto');
  PERFORM pg_temp.ok(pg_temp.pede('entrar_email', '10.0.0.2') ? 'email_codigo', 'outra rede pede ao mesmo tempo');
  PERFORM pg_temp.ok(rx_painel_codigo_conferir('entrar', d1, c1, '10.0.0.1', 'teste') ? 'usuario_id', 'o primeiro código continua valendo');
  PERFORM pg_temp.ok((SELECT count(*) = 0 FROM painel_desafios WHERE usado_em IS NULL), 'o código certo cancela os outros');
  PERFORM pg_temp.passa_hora();
  FOR i IN 1..18 LOOP PERFORM pg_temp.pede('entrar_email', '10.1.0.' || i); END LOOP;
  PERFORM pg_temp.ok((SELECT count(*) = 20 FROM painel_registro WHERE evento = 'codigo_pedido'), 'redes novas: até 20 pedidos no dia');
  PERFORM pg_temp.ok(pg_temp.pede('entrar_email', '10.2.0.1')->'resposta'->>'mensagem' LIKE 'Já foram pedidos muitos códigos hoje%', 'a rede nova seguinte para');
  PERFORM pg_temp.ok(pg_temp.pede('entrar', '10.2.0.1', 'senha-de-teste-123') ? 'email_codigo', 'com a senha certa, a dona entra de qualquer rede');
  PERFORM pg_temp.passa_hora();
  INSERT INTO painel_registro (evento, usuario_id, cliente_id, ip) SELECT 'entrada', id, cliente_id, '10.3.0.1' FROM painel_usuarios WHERE cliente_id = 'CLI-341';
  PERFORM pg_temp.ok(pg_temp.pede('entrar_email', '10.3.0.1') ? 'email_codigo', 'da rede de sempre, a dona pede só com o e-mail');
  FOR i IN 1..30 LOOP PERFORM pg_temp.pede('entrar', '10.4.0.' || i, 'senha-de-teste-123'); END LOOP;
  PERFORM pg_temp.ok((SELECT count(*) = 40 FROM painel_registro WHERE evento = 'codigo_pedido'), 'o teto do dia, com a senha certa, é 40');
END $$;

-- Central
INSERT INTO central_acesso (id, usuario, senha_hash) VALUES (1, 'adm@exemplo.com', crypt('senha-da-central-1', gen_salt('bf', 4)))
  ON CONFLICT (id) DO UPDATE SET usuario = EXCLUDED.usuario, senha_hash = EXCLUDED.senha_hash;
DELETE FROM central_registro;
CREATE FUNCTION pg_temp.central(ip text, email text, senha text, acao text DEFAULT 'entrar') RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_central_preparar(acao, '', jsonb_build_object('email', email, 'senha', senha), ip, 'teste') $$;
DO $$
DECLARE i int; r jsonb;
BEGIN
  FOR i IN 1..25 LOOP PERFORM pg_temp.central('10.5.0.' || i, 'errado@exemplo.com', 'x'); END LOOP;
  PERFORM pg_temp.ok(pg_temp.central('10.6.0.1', 'adm@exemplo.com', 'senha-da-central-1') ? 'desafio', '25 e-mails errados não fecham a Central');
  FOR i IN 1..5 LOOP r := pg_temp.central('10.7.0.1', 'errado@exemplo.com', 'x'); END LOOP;
  PERFORM pg_temp.ok(r->'resposta'->>'mensagem' LIKE 'Muitas tentativas%' AND r ? 'aviso_equipe', '5 erros bloqueiam a rede e avisam');
  PERFORM pg_temp.ok(pg_temp.central('10.7.0.1', 'adm@exemplo.com', 'senha-da-central-1')->'resposta'->>'mensagem' LIKE 'Entrada bloqueada%', 'a rede bloqueada não entra nem com a senha certa');
  FOR i IN 1..19 LOOP PERFORM pg_temp.central('10.8.0.' || i, 'adm@exemplo.com', 'x'); END LOOP;
  r := pg_temp.central('10.8.0.20', 'adm@exemplo.com', 'x');
  PERFORM pg_temp.ok(r ? 'aviso_equipe', '20 senhas erradas: avisa');
  PERFORM pg_temp.ok(pg_temp.central('10.9.0.1', 'adm@exemplo.com', 'senha-da-central-1')->'resposta'->>'mensagem' LIKE 'Entrada bloqueada%', 'rede nova espera');
  PERFORM pg_temp.ok(rx_central_resposta_bloqueio('10.9.0.1') IS NULL, 'o aparelho lembrado e o código seguem');
  PERFORM pg_temp.ok(pg_temp.central('10.9.0.1', 'adm@exemplo.com', '', 'senha_pedir') ? 'desafio', '"Esqueci a senha" segue');
  INSERT INTO central_registro (evento, ip) VALUES ('entrada', '10.9.0.2');
  PERFORM pg_temp.ok(pg_temp.central('10.9.0.2', 'adm@exemplo.com', 'senha-da-central-1') ? 'desafio', 'a rede de sempre do administrador entra');
END $$;
ROLLBACK;
