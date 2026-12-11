-- Teste do sql/191 (DEC-348): o aviso à Maria de quem criou a conta e parou no meio do cadastro, ligado. Num banco LOCAL
-- com instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve), rodado da raiz do repositório (o \i).
-- Tudo roda numa transação desfeita no fim; os dados são inventados.
-- Confere: no banco-modelo, o onboarding.parado está na maria_eventos e a retomada_maria_conectar é SIM, e as duas chaves
-- não estão na config_segredos (nenhum valor secreto); o SQL entra no fim da lista, sem tirar os outros tipos e sem repetir
-- (rodando de novo), e a lista vazia vira só o onboarding.parado; a descrição diz que está ligado; sem mexer em nenhuma
-- chave à mão, quem parou em "Conectar o WhatsApp" gera um onboarding.parado (conectar_whatsapp), uma vez, e quem parou em
-- "Sobre a clínica" (o parado_aviso do 25) também; a retomada por e-mail segue desligada.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/63_onboarding_maria_sql191_teste.sql
BEGIN;
SET client_min_messages = notice;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE NOTICE 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.lista() RETURNS text[] LANGUAGE sql AS $$
  SELECT string_to_array(regexp_replace(COALESCE(valor, ''), '\s', '', 'g'), ',') FROM central_config WHERE chave = 'maria_eventos' $$;
CREATE FUNCTION pg_temp.h(n numeric) RETURNS text LANGUAGE sql AS $$
  SELECT to_char((now() - n * interval '1 hour') AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS');
$$;

-- 1) O banco-modelo (todos os sql/, com o 191): ligado, e sem segredo nas chaves.
SELECT pg_temp.ok('onboarding.parado' = ANY (pg_temp.lista()), 'no banco-modelo, o onboarding.parado está na maria_eventos');
SELECT pg_temp.ok((SELECT upper(btrim(valor)) FROM central_config WHERE chave = 'retomada_maria_conectar') = 'SIM', 'a retomada_maria_conectar é SIM');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM config_segredos WHERE nome IN ('maria_eventos', 'retomada_maria_conectar', 'retomada_email', 'retomada_consulta_maria')),
                  'as chaves são da central_config: nenhuma está na config_segredos');
SELECT pg_temp.ok((SELECT valor FROM central_config WHERE chave = 'retomada_email') = '' AND (SELECT valor FROM central_config WHERE chave = 'retomada_consulta_maria') = '',
                  'o e-mail da retomada e a consulta à Maria seguem desligados');

-- 2) Rodar de novo: entra no fim, sem tirar os outros e sem repetir.
UPDATE central_config SET valor = 'ficha.iniciada, ficha.concluida,chat.iniciado,cliente.golive' WHERE chave = 'maria_eventos';
UPDATE central_config SET valor = '' WHERE chave = 'retomada_maria_conectar';
\i sql/191_onboarding_maria_ligar.sql
SELECT pg_temp.ok(pg_temp.lista() = ARRAY['ficha.iniciada', 'ficha.concluida', 'chat.iniciado', 'cliente.golive', 'onboarding.parado'],
                  'o onboarding.parado entra no fim, os outros tipos ficam na mesma ordem');
SELECT pg_temp.ok((SELECT upper(btrim(valor)) FROM central_config WHERE chave = 'retomada_maria_conectar') = 'SIM', 'a chave volta a SIM');
\i sql/191_onboarding_maria_ligar.sql
SELECT pg_temp.ok((SELECT count(*) FROM unnest(pg_temp.lista()) t WHERE t = 'onboarding.parado') = 1, 'rodando de novo, não repete');
UPDATE central_config SET valor = '' WHERE chave = 'maria_eventos';
\i sql/191_onboarding_maria_ligar.sql
SELECT pg_temp.ok(pg_temp.lista() = ARRAY['onboarding.parado'], 'a lista vazia vira só o onboarding.parado');
SELECT pg_temp.ok((SELECT descricao LIKE '%onboarding.parado (ligado no sql/191, DEC-348%' FROM central_config WHERE chave = 'maria_eventos'), 'a descrição diz que está ligado');

-- 3) O efeito, sem mexer em nenhuma chave à mão: "Conectar o WhatsApp" e "Sobre a clínica".
DELETE FROM maria_saida;
INSERT INTO cadastro (cliente_id, email, telefone, status, ativo, modalidade, plano, data_golive, onboarding_status, data_aceite,
                      numero_whatsapp, aprovacao_conteudo, interna, representante_nome, nome_exibicao, atualizado_em, dono_whatsapp)
VALUES ('CLI-T191-W1', 'w1@clinica-t191.test', '41999991104', 'Em implantação', 'NAO', 'teste', '', '', 'Concluido', pg_temp.h(2), '41999991104', 'SIM', '', 'Davi Inventado', 'Clínica Nova Inventada', '', '41999991199'),
       ('CLI-T191-C1', 'c1@clinica-t191.test', '41999991103', 'Em teste', 'SIM', 'teste', '', '', '', pg_temp.h(100), '', '', '', 'Caio Inventado', '', '', '41999991198');
INSERT INTO aceites_documentos (cliente_id, documento, versao, contexto, ip, user_agent, aceito_em)
SELECT x, 'termos', '2026-12-v12', 'cadastro_conta', '9.9.8.1', 'teste', now() FROM unnest(ARRAY['CLI-T191-W1', 'CLI-T191-C1']) x;
SELECT rx_retomada_maria_conectar();
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE ref_externa = 'CLI-T191-W1' AND tipo = 'onboarding.parado' AND ocorrencia = 'conectar'
    AND corpo#>>'{dados,etapa}' = 'conectar_whatsapp' AND corpo#>>'{pessoa,telefone}' = '5541999991199') = 1,
  'parou em "Conectar o WhatsApp": o onboarding.parado (conectar_whatsapp), ao WhatsApp do responsável');
SELECT rx_retomada_maria_conectar();
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE ref_externa = 'CLI-T191-W1' AND tipo = 'onboarding.parado') = 1, 'uma vez por conta');
UPDATE cadastro SET parado_aviso = to_char(now(), 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T191-C1';
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE ref_externa = 'CLI-T191-C1' AND tipo = 'onboarding.parado') = 1,
  'parou em "Sobre a clínica" (o parado_aviso do 25): o onboarding.parado entra na fila');

-- 4) O teto de 3 do pago parado: o 4º aviso não sai; o do 3º dia (teste) e o do conectar não entram na conta.
INSERT INTO cadastro (cliente_id, email, telefone, status, ativo, modalidade, plano, data_golive, onboarding_status, data_aceite,
                      numero_whatsapp, aprovacao_conteudo, interna, representante_nome, atualizado_em, dono_whatsapp)
VALUES ('CLI-T191-P1', 'p1@clinica-t191.test', '41999991105', 'Pago', 'NAO', 'contratado', 'Essencial', '', '', pg_temp.h(24 * 3),
        '', '', '', 'Eva Inventada', '', '41999991197');
UPDATE cadastro SET parado_aviso = to_char(now(), 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T191-P1';
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE ref_externa = 'CLI-T191-P1' AND tipo = 'onboarding.parado') = 1, 'o aviso do 3º dia sai');
UPDATE cadastro SET data_aceite = pg_temp.h(24 * 200) WHERE cliente_id = 'CLI-T191-P1';
UPDATE cadastro SET parado_aviso = to_char(now() - interval '60 days', 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T191-P1';
UPDATE cadastro SET parado_aviso = to_char(now() - interval '30 days', 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T191-P1';
UPDATE cadastro SET parado_aviso = to_char(now() - interval '10 days', 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T191-P1';
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE ref_externa = 'CLI-T191-P1' AND tipo = 'onboarding.parado') = 4,
  'o do 3º dia mais os 3 do pago parado saem (o do 3º dia não entra na conta do teto)');
UPDATE cadastro SET parado_aviso = to_char(now() - interval '5 days', 'YYYY-MM-DD') WHERE cliente_id = 'CLI-T191-P1';
SELECT pg_temp.ok((SELECT count(*) FROM maria_saida WHERE ref_externa = 'CLI-T191-P1' AND tipo = 'onboarding.parado') = 4,
  'o 4º aviso do pago parado não sai');

ROLLBACK;
