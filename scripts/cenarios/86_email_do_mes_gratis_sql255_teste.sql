-- Teste do sql/255 e do sql/257 (DEC-454 e DEC-457): o e-mail à clínica que ganhou 1 mês grátis por indicar outra. Num banco LOCAL com
-- instalacao/, sql/historico/ e sql/ aplicados (o banco-modelo dos cenários serve), rodado da raiz do repositório (o \i).
-- Tudo roda numa transação desfeita no fim; as clínicas, os endereços e as cobranças são inventados.
-- Confere: o ganho antigo não manda nada; o texto certo e exato para cada forma de pagar; o primeiro só depois que a
-- cobrança saiu mesmo e se era a próxima; um e-mail por mês, também com duas rodadas ou uma queda no meio; o estorno, a
-- cancelada, a de saída marcada e a fora do programa sem e-mail; a falha não mexe no mês; sem o nome da indicada nem valor.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/86_email_do_mes_gratis_sql255_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
-- Um horário fixo do dia de hoje (ou de daqui a N dias), em Brasília.
CREATE FUNCTION pg_temp.as_(p_hora text, p_dias int DEFAULT 0) RETURNS timestamptz LANGUAGE sql AS $$
  SELECT ((rx_indicacao_hoje() + p_dias) + p_hora::time) AT TIME ZONE 'America/Sao_Paulo' $$;
CREATE FUNCTION pg_temp.ind(p text) RETURNS indicacoes LANGUAGE sql AS $$ SELECT * FROM indicacoes WHERE indicado = p $$;
CREATE FUNCTION pg_temp.mail(p text) RETURNS indicacao_emails LANGUAGE sql AS $$ SELECT m.* FROM indicacao_emails m JOIN indicacoes i ON i.id = m.indicacao_id WHERE i.indicado = p $$;
CREATE FUNCTION pg_temp.texto(p text) RETURNS text LANGUAGE sql AS $$ SELECT rx_indicacao_email_texto((pg_temp.ind(p)).id) $$;
CREATE FUNCTION pg_temp.responder(p_tipo text, p_ok boolean, p_resumo text) RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE v bigint;
BEGIN
  UPDATE central_pedidos_asaas SET status = 'enviando', tentado_em = now() WHERE id = (SELECT min(id) FROM central_pedidos_asaas WHERE tipo = p_tipo AND status = 'pendente') RETURNING id INTO v;
  IF v IS NULL THEN RAISE EXCEPTION 'ERRO: nenhum pedido % na fila', p_tipo; END IF;
  RETURN rx_asaas_pedido_resultado(v, p_ok, p_resumo, '[]');
END $$;
CREATE FUNCTION pg_temp.cob(p_id text, p_dias int, p_ass text) RETURNS jsonb LANGUAGE sql AS $$
  SELECT jsonb_build_object('id', p_id, 'status', 'PENDING', 'valor', 599, 'vencimento', to_char(rx_indicacao_hoje() + p_dias, 'YYYY-MM-DD'), 'assinatura', p_ass, 'taxa', false) $$;
CREATE TEMP TABLE r (rodada text, indicacao_id bigint, para text, assunto text, html text, aviso_equipe text);
UPDATE central_config SET valor = 'SIM' WHERE chave = 'indicacao_ligada';

-- M paga por mês, V anual à vista, X por Pix combinado, P anual parcelado; as indicadas pagaram há 8 dias.
INSERT INTO cadastro (cliente_id, nome_exibicao, representante_nome, email, status, modalidade, plano, valor_mensal, _ciclo, _forma_pagamento, asaas_ultimo_pagamento, asaas_assinatura_id, pagamento_fora_asaas)
VALUES ('CLI-T255-M', 'Clínica Exemplo M', 'Pessoa M', 'M@exemplo.invalid', 'Ativo', 'contratado', 'Gestão', '599,00', 'mensal', 'boleto', '2026-11-20', 'sub_m', ''),
       ('CLI-T255-V', 'Clínica Exemplo V', 'Pessoa V', 'v@exemplo.invalid', 'Ativo', 'contratado', 'Gestão', '5.990,00', 'anual', 'avista', '2026-11-20', 'sub_v', ''),
       ('CLI-T255-X', 'Clínica Exemplo X', 'Pessoa X', 'x@exemplo.invalid', 'Ativo', 'contratado', 'Gestão', '599,00', 'mensal', '', '2026-11-20', '', 'SIM'),
       ('CLI-T255-P', 'Clínica Exemplo P', 'Pessoa P', 'p@exemplo.invalid', 'Ativo', 'contratado', 'Gestão', '599,00', 'anual', 'parcelado', '2026-11-20', 'sub_p', '');
INSERT INTO cadastro (cliente_id, nome_exibicao, status, modalidade, plano) SELECT 'CLI-T255-' || k, 'Indicada Secreta ' || k, 'Pago', 'contratado', 'Essencial'
  FROM unnest(ARRAY['m1', 'm2', 'v1', 'x1', 'x2', 'p1', 'velha']) k;
INSERT INTO indicacoes (quem_indicou, indicado, codigo, estado, pago_em, pagamento_id, libera_em)
SELECT 'CLI-T255-' || a, 'CLI-T255-' || b, 'X', 'pagou', now() - interval '8 days', 'pay_' || b, rx_indicacao_hoje() - 1
  FROM (VALUES ('M', 'm1'), ('M', 'm2'), ('V', 'v1'), ('X', 'x1'), ('X', 'x2'), ('P', 'p1')) z(a, b);

-- O ganho antigo: a linha já ganha no Merge nunca tem e-mail, nem quando o mês é usado depois.
INSERT INTO indicacoes (quem_indicou, indicado, codigo, estado, pago_em, pagamento_id, mes_ganho_em)
VALUES ('CLI-T255-X', 'CLI-T255-velha', 'X', 'mes_ganho', now() - interval '30 days', 'pay_velha', now() - interval '20 days');
\i sql/255_email_do_mes_gratis.sql
\i sql/257_aviso_do_mes_gratis_nao_se_perde.sql
SELECT pg_temp.ok((SELECT count(*) = 0 FROM indicacao_emails), 'o sql/255 roda de novo e não cria e-mail para ganho antigo');
UPDATE indicacoes SET estado = 'conferir', motivo = 'pix_combinado' WHERE indicado = 'CLI-T255-velha';
SELECT pg_temp.ok((SELECT count(*) = 0 FROM indicacao_emails), 'o ganho antigo muda de estado: sem e-mail');

-- O ganho: a conferência do pagamento pelo 31.
SELECT rx_indicacao_rodada();
SELECT pg_temp.responder('indicacao_conferir', true, 'ok RECEIVED x') FROM generate_series(1, 6);
SELECT pg_temp.ok((SELECT count(*) = 6 FROM indicacao_emails) AND (SELECT count(*) = 6 FROM indicacoes WHERE estado = 'mes_ganho' AND quem_indicou LIKE 'CLI-T255-%'), 'seis meses ganhos: uma linha de e-mail para cada um');

-- O texto por forma de pagar. Mensal e parcelado esperam a cobrança sair.
SELECT pg_temp.ok(pg_temp.texto('CLI-T255-m1') = '' AND pg_temp.texto('CLI-T255-p1') = '', 'mensal e parcelado: ganho, mas a cobrança ainda não saiu, nada sai');
SELECT pg_temp.ok(pg_temp.texto('CLI-T255-v1') = 'equipe' AND pg_temp.texto('CLI-T255-x1') = 'equipe', 'anual à vista e Pix combinado: o texto da equipe');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_indicacao_emails_reservar(20, pg_temp.as_('07:59'))) AND (SELECT count(*) = 0 FROM rx_indicacao_emails_reservar(20, pg_temp.as_('20:00'))), 'antes das 8h e a partir das 20h: nada');

-- Quem não recebe: fora do programa, saída marcada, cancelada, estorno, programa desligado.
INSERT INTO indicacao_fora (cliente_id, motivo) VALUES ('CLI-T255-X', 'teste');
SELECT pg_temp.ok(pg_temp.texto('CLI-T255-x1') = '', 'fora do programa: nada sai');
DELETE FROM indicacao_fora WHERE cliente_id = 'CLI-T255-X';
UPDATE cadastro SET cancelar_em = '2099-01-10' WHERE cliente_id = 'CLI-T255-X';
SELECT pg_temp.ok(pg_temp.texto('CLI-T255-x1') = '', 'cancelamento marcado: nada sai');
UPDATE cadastro SET cancelar_em = '', status = 'Cancelado' WHERE cliente_id = 'CLI-T255-X';
SELECT pg_temp.ok(pg_temp.texto('CLI-T255-x1') = '', 'cancelada: nada sai');
UPDATE cadastro SET status = 'Ativo' WHERE cliente_id = 'CLI-T255-X';
UPDATE central_config SET valor = 'NAO' WHERE chave = 'indicacao_ligada';
UPDATE central_config SET valor = 'producao' WHERE chave = 'asaas_ambiente';
SELECT pg_temp.ok(pg_temp.texto('CLI-T255-x1') = '', 'programa desligado: nada sai');
UPDATE central_config SET valor = 'SIM' WHERE chave = 'indicacao_ligada';
SELECT rx_asaas_foto_gravar('CLI-T255-x2', true, '[{"id": "pay_x2", "status": "REFUNDED", "valor": 299, "vencimento": "2026-12-01"}]');
SELECT pg_temp.ok(pg_temp.texto('CLI-T255-x2') = '' AND pg_temp.texto('CLI-T255-x1') = 'equipe', 'o pagamento da indicada estornado: nada sai desse mês, só do outro');

-- A rodada das 10h: V e x1. O texto exato, sem o nome da indicada nem valor.
INSERT INTO r SELECT 'um', * FROM rx_indicacao_emails_reservar(20, pg_temp.as_('10:00'));
SELECT pg_temp.ok((SELECT string_agg(para, ',' ORDER BY para) = 'v@exemplo.invalid,x@exemplo.invalid' FROM r), 'a rodada: um e-mail para a V e um para a X, no e-mail do cadastro');
SELECT pg_temp.ok((SELECT bool_and(html LIKE '%<p>A clínica que você indicou pagou a primeira mensalidade e já passaram os 7 dias, então você ganhou 1 mês grátis. A equipe vai lançar no seu contrato e te passa a nova data. Obrigada pela indicação.</p>%'
                    AND assunto = 'Você ganhou 1 mês grátis — RXSync' AND html LIKE '%max-width:600px%' AND html NOT LIKE '%Secreta%' AND html NOT LIKE '%R$%' AND aviso_equipe = '') FROM r), 'o segundo texto, palavra por palavra');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_indicacao_emails_reservar(20, pg_temp.as_('10:15'))), 'outra rodada logo depois: nada (reservado)');

-- A V: a queda no meio (nada gravado). Tenta de novo depois de 30 minutos, com o mesmo conteúdo; grava uma vez só.
SELECT pg_temp.ok((SELECT count(*) = 2 AND bool_and(EXISTS (SELECT 1 FROM r WHERE r.indicacao_id = z.indicacao_id AND r.html = z.html AND r.para = z.para)) FROM rx_indicacao_emails_reservar(20, pg_temp.as_('10:31')) z),
                  'caiu no meio: a mesma indicação (a mesma chave do Resend) e o mesmo conteúdo');
SELECT rx_indicacao_email_gravar((pg_temp.ind('CLI-T255-v1')).id, 're_v1', '');
SELECT rx_indicacao_email_gravar((pg_temp.ind('CLI-T255-v1')).id, '', 'tarde demais');
SELECT pg_temp.ok((SELECT resend_id = 're_v1' AND enviado_em IS NOT NULL AND ultimo_erro = '' FROM pg_temp.mail('CLI-T255-v1')), 'enviado: fica o id do Resend');
UPDATE indicacoes SET estado = 'mes_ganho', motivo = '', mes_ganho_em = now() WHERE indicado = 'CLI-T255-v1';
-- A X: o Resend falha; o mês fica como estava; 23 horas depois da primeira tentativa, para e avisa a equipe uma vez.
SELECT rx_indicacao_email_gravar((pg_temp.ind('CLI-T255-x1')).id, '', 'tempo esgotado');
SELECT pg_temp.ok((SELECT estado = 'mes_ganho' AND mes_ganho_em IS NOT NULL FROM pg_temp.ind('CLI-T255-x1')) AND (SELECT enviado_em IS NULL AND ultimo_erro = 'tempo esgotado' FROM pg_temp.mail('CLI-T255-x1')), 'a falha do e-mail não mexe no mês grátis');
INSERT INTO r SELECT 'fim', * FROM rx_indicacao_emails_reservar(20, pg_temp.as_('09:00', 1));
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(para = '' AND aviso_equipe LIKE '%CLI-T255-X%23 horas%tempo esgotado%Confira no Resend%continua valendo.') FROM r WHERE rodada = 'fim'), '23 horas: não tenta mais e avisa a equipe');
-- O sql/257: o aviso que não foi confirmado volta 30 minutos depois; o mês que deixou de valer não é dado como valendo.
SELECT pg_temp.ok((SELECT encerrado_em IS NULL AND aviso_pendente = 'nao_confirmado' FROM pg_temp.mail('CLI-T255-x1')) AND (SELECT count(*) = 0 FROM rx_indicacao_emails_reservar(20, pg_temp.as_('09:15', 1))), 'o aviso ainda não saiu: fica pendente, seguro por 30 minutos');
SELECT rx_asaas_foto_gravar('CLI-T255-x1', true, '[{"id": "pay_x1", "status": "REFUNDED", "valor": 299, "vencimento": "2026-12-01"}]');
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(para = '' AND aviso_equipe LIKE '%CLI-T255-X%23 horas%se ele saiu.' AND aviso_equipe NOT LIKE '%valendo%') FROM rx_indicacao_emails_reservar(20, pg_temp.as_('09:31', 1))), 'a rodada caiu: o aviso volta; com o estorno, sem dizer que o mês vale');
SELECT rx_asaas_foto_gravar('CLI-T255-x1', true, '[]');
UPDATE indicacoes SET estado = 'nao_valeu' WHERE indicado = 'CLI-T255-x1';
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(aviso_equipe LIKE '%se ele saiu.' AND aviso_equipe NOT LIKE '%valendo%') FROM rx_indicacao_emails_reservar(20, pg_temp.as_('10:02', 1))), 'a indicação em "não valeu": também sem a frase');
UPDATE indicacoes SET estado = 'mes_ganho' WHERE indicado = 'CLI-T255-x1';
UPDATE cadastro SET status = 'Cancelado' WHERE cliente_id = 'CLI-T255-X';
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(aviso_equipe LIKE '%se ele saiu.' AND aviso_equipe NOT LIKE '%valendo%') FROM rx_indicacao_emails_reservar(20, pg_temp.as_('10:33', 1))), 'quem indicou cancelada: também sem a frase');
UPDATE cadastro SET status = 'Ativo', cancelar_em = '2099-01-10' WHERE cliente_id = 'CLI-T255-X';
SELECT pg_temp.ok(NOT rx_indicacao_mes_vale((pg_temp.ind('CLI-T255-x1')).id), 'com a saída marcada: o mês não é dado como valendo');
UPDATE cadastro SET cancelar_em = '', cliente_id = 'CLI-T255-X-saiu' WHERE cliente_id = 'CLI-T255-X';
SELECT pg_temp.ok(NOT rx_indicacao_mes_vale((pg_temp.ind('CLI-T255-x1')).id), 'sem o cadastro de quem indicou: também não');
UPDATE cadastro SET cliente_id = 'CLI-T255-X' WHERE cliente_id = 'CLI-T255-X-saiu';
INSERT INTO indicacao_fora (cliente_id, motivo) VALUES ('CLI-T255-X', 'teste');
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(aviso_equipe LIKE '%continua valendo.') FROM rx_indicacao_emails_reservar(20, pg_temp.as_('11:04', 1))), 'só fora do programa: a frase fica, o mês já ganho vale');
DELETE FROM indicacao_fora WHERE cliente_id = 'CLI-T255-X';
SELECT pg_temp.ok(rx_indicacao_email_avisado(jsonb_build_array((pg_temp.ind('CLI-T255-x1')).id, (pg_temp.ind('CLI-T255-v1')).id)) = 1
                  AND (SELECT encerrado_motivo = 'nao_confirmado' AND encerrado_em IS NOT NULL AND aviso_pendente = '' FROM pg_temp.mail('CLI-T255-x1')), 'o aviso saiu: agora o e-mail se encerra');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_indicacao_emails_reservar(20, pg_temp.as_('11:45', 1))), 'e nunca mais, nem para a V já enviada');

-- M e P: os dois meses da M na mesma foto; o e-mail só depois do DELETE.
SELECT rx_asaas_foto_gravar('CLI-T255-M', true, jsonb_build_array(pg_temp.cob('pay_ma', 10, 'sub_m'), pg_temp.cob('pay_mb', 40, 'sub_m')));
SELECT rx_asaas_foto_gravar('CLI-T255-P', true, jsonb_build_array(pg_temp.cob('pay_pa', 3, 'sub_p')));
SELECT rx_indicacao_rodada();
SELECT pg_temp.ok((SELECT count(*) = 3 FROM indicacoes WHERE estado = 'usando') AND pg_temp.texto('CLI-T255-m1') = '' AND pg_temp.texto('CLI-T255-p1') = '', 'na fila do Asaas: ainda nada sai');
SELECT pg_temp.responder('indicacao_mes_conferir', true, 'ok PENDING x') FROM generate_series(1, 3);
-- O primeiro DELETE da M é recusado; o segundo (a cobrança de daqui a 40 dias) e o da P dão certo.
SELECT pg_temp.responder('indicacao_mes', false, 'erro: não pode');
SELECT pg_temp.responder('indicacao_mes', true, 'ok x apagada') FROM generate_series(1, 2);
SELECT pg_temp.ok((SELECT estado = 'conferir' FROM pg_temp.ind('CLI-T255-m1')) AND pg_temp.texto('CLI-T255-m1') = '', 'o Asaas recusou tirar a cobrança: nada sai');
SELECT pg_temp.ok((SELECT estado = 'mes_usado' FROM pg_temp.ind('CLI-T255-m2')) AND pg_temp.texto('CLI-T255-m2') = '', 'saiu a de 40 dias, mas a de 10 ainda vem: o texto seria falso, nada sai');
SELECT pg_temp.ok(pg_temp.texto('CLI-T255-p1') = 'cobranca', 'o parcelado, com vencimento daqui a 3 dias: a cobrança saiu, o primeiro texto');
SELECT rx_asaas_foto_gravar('CLI-T255-M', true, '[]');
SELECT pg_temp.ok(pg_temp.texto('CLI-T255-m2') = 'cobranca', 'sem outra cobrança antes dela: o primeiro texto');
UPDATE cadastro SET asaas_assinatura_id = 'sub_nova' WHERE cliente_id = 'CLI-T255-M';
SELECT pg_temp.ok(pg_temp.texto('CLI-T255-m2') = '', 'a assinatura foi trocada: a próxima cobrança é outra, nada sai');
UPDATE cadastro SET asaas_assinatura_id = 'sub_m', email = 'sem-arroba' WHERE cliente_id = 'CLI-T255-M';
INSERT INTO r SELECT 'cob', * FROM rx_indicacao_emails_reservar(20, pg_temp.as_('11:00'));
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(html LIKE '%<p>A clínica que você indicou pagou a primeira mensalidade e já passaram os 7 dias, então você ganhou 1 mês grátis. Ele vale para a sua próxima cobrança com vencimento daqui a 3 dias ou mais, que não vai sair. Obrigada pela indicação.</p>%'
                    AND html NOT LIKE '%Secreta%' AND html NOT LIKE '%R$%') FROM r WHERE rodada = 'cob' AND para = 'p@exemplo.invalid'), 'o primeiro texto, palavra por palavra');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM r WHERE rodada = 'cob' AND para = '' AND aviso_equipe LIKE '%CLI-T255-M%não tem e-mail válido%'), 'sem e-mail válido: o aviso à equipe');
SELECT rx_indicacao_email_avisado(jsonb_build_array((pg_temp.ind('CLI-T255-m2')).id));
SELECT pg_temp.ok((SELECT count(*) = 0 FROM rx_indicacao_emails_reservar(20, pg_temp.as_('11:15'))), 'confirmado, o aviso sai uma vez só');
UPDATE cadastro SET email = 'm@exemplo.invalid' WHERE cliente_id = 'CLI-T255-M';
SELECT pg_temp.ok((SELECT count(*) = 1 FROM rx_indicacao_emails_reservar(20, pg_temp.as_('11:20')) WHERE para = 'm@exemplo.invalid'), 'corrigido o e-mail, sai');

-- O que não cabe mais: o vencimento perto e o mês lançado à mão antes do e-mail.
SELECT pg_temp.ok(rx_indicacao_email_texto((pg_temp.ind('CLI-T255-p1')).id, rx_indicacao_hoje() + 1) = 'prazo', 'a 2 dias do vencimento: o texto não vale mais');
UPDATE indicacao_emails SET primeira_em = NULL, reservado_em = NULL, texto = '' WHERE indicacao_id = (pg_temp.ind('CLI-T255-p1')).id;
SELECT pg_temp.ok((SELECT count(*) = 1 FROM rx_indicacao_emails_reservar(20, pg_temp.as_('08:00', 1)) WHERE aviso_equipe LIKE '%CLI-T255-P%não saiu a tempo%' AND para = ''), 'o prazo passou: o aviso à equipe, sem e-mail');
SELECT rx_asaas_foto_gravar('CLI-T255-x2', true, '[]');
UPDATE indicacoes SET estado = 'mes_usado' WHERE indicado = 'CLI-T255-x2';
SELECT pg_temp.ok(pg_temp.texto('CLI-T255-x2') = 'lancado', 'lançado à mão antes do e-mail: o texto "vai lançar" não sai');

-- A falha ao criar o e-mail não desfaz o mês.
UPDATE indicacoes SET estado = 'pagou', mes_ganho_em = NULL WHERE indicado = 'CLI-T255-x2';
DELETE FROM indicacao_emails WHERE indicacao_id = (pg_temp.ind('CLI-T255-x2')).id;
ALTER TABLE indicacao_emails ADD CONSTRAINT t255_quebra CHECK (tentativas < 0) NOT VALID;
SET client_min_messages = error;
UPDATE indicacoes SET estado = 'mes_ganho', mes_ganho_em = now() WHERE indicado = 'CLI-T255-x2';
SET client_min_messages = warning;
SELECT pg_temp.ok((SELECT estado = 'mes_ganho' FROM pg_temp.ind('CLI-T255-x2')) AND NOT EXISTS (SELECT 1 FROM indicacao_emails WHERE indicacao_id = (pg_temp.ind('CLI-T255-x2')).id), 'o e-mail falhou ao nascer: o mês grátis continua');
ROLLBACK;
