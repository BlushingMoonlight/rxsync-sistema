-- Dados de teste do MOTOR da prospecção (sql/032: workflows 50 a 53) para o banco LOCAL do simulador. Nunca rodar na produção.
-- Rode depois de 04_central_dados.sql, 04_clientes_dados.sql e 54_prospeccao_dados.sql. No banco LOCAL:
--   fixa o relógio da prospecção numa quarta-feira, 14/10/2026, 10h30 em Brasília (rx.agora; dentro da janela 9h–11h30);
--   liga as chaves do motor e as duas que só um SQL liga (na produção ficam NAO até a Política v10 e o balanceamento);
--   CMP-0901 ativa; CJ-0901 ativo (prospec-01) com três anúncios ativos (AN-0901, AN-0902 com um follow-up e AN-0903);
--   o celular 41 99999-0009 na clínica CLI-TESTE-ESS (cliente: nunca pode ser abordado);
--   leads: PX-AAAAA (fila, 80 pontos), PX-CCCCC (fila, 60), PX-DDDDD (enviado pelo AN-0902, follow-up vencido),
--   PX-EEEEE (respondeu, IA), PX-FFFFF (para aprovar), PX-GGGGG (fila, mas o telefone é da clínica);
--   sinais de vida do 52 (há 5 minutos) e do 53 (rotina das 3h40 de hoje), sem os quais o disparo para (sql/034).
ALTER DATABASE rx_cenario SET rx.agora = '2026-10-14 10:30:00-03';
UPDATE central_config SET valor = 'SIM' WHERE chave IN ('prosp_busca', 'prosp_ia', 'prosp_disparo', 'prosp_politica_v10', 'prosp_balanceamento');
UPDATE cadastro SET numero_whatsapp = '41999990009' WHERE cliente_id = 'CLI-TESTE-ESS';
UPDATE prosp_campanhas SET situacao = 'ativa' WHERE id = 'CMP-0901';
UPDATE prosp_anuncios SET situacao = 'ativo' WHERE id = 'AN-0901';
INSERT INTO prosp_anuncios (id, conjunto_id, nome, situacao) VALUES ('AN-0902', 'CJ-0901', 'B · Agenda cheia', 'ativo'), ('AN-0903', 'CJ-0901', 'C · Pergunta', 'ativo');
INSERT INTO prosp_versoes (tipo, objeto_id, versao, config) VALUES
  ('anuncio', 'AN-0902', 1, (rx_prosp_validar('anuncio', '{"abordagem": "Olá, {nome}! Sou a assistente virtual da {marca} e achei vocês no Google Maps. A agenda de {cidade} anda cheia?",
     "followups": [{"dias_uteis": 2, "texto": "Oi de novo! Só queria saber se faz sentido para a {nome}. Posso mandar o link do teste grátis?"}]}', '{"marca": "RXSync"}')->'config')),
  ('anuncio', 'AN-0903', 1, (rx_prosp_validar('anuncio', '{"abordagem": "Oi! Aqui é a assistente virtual da {marca}. Vi a {nome} no Google Maps: vocês respondem os pacientes no WhatsApp?"}', '{"marca": "RXSync"}')->'config'));
INSERT INTO prosp_leads (id, campanha_id, conjunto_id, anuncio_id, anuncio_versao, numero_id, nome, telefone, jid, cidade, bairro, nicho, nota, avaliacoes, categoria, pontos,
                         situacao, mensagens_enviadas, proximo_envio_em, enviada_em, respondeu_em, ultimo_contato_em, criado_em, apagar_em) VALUES
  ('PX-AAAAA', 'CMP-0901', 'CJ-0901', NULL, NULL, 1, 'Clínica Sorriso', '5541999990001', '', 'Curitiba', 'Batel', 'dentista', 4.8, 120, 'Dentista', 80, 'na_fila', 0, NULL, NULL, NULL, NULL, '2026-10-13 09:00-03', '2027-01-11'),
  ('PX-CCCCC', 'CMP-0901', 'CJ-0901', NULL, NULL, 1, 'Odonto Centro', '5541999990002', '', 'Curitiba', 'Centro', 'dentista', 4.2, 30, 'Dentista', 60, 'na_fila', 0, NULL, NULL, NULL, NULL, '2026-10-13 09:00-03', '2027-01-11'),
  ('PX-DDDDD', 'CMP-0901', 'CJ-0901', 'AN-0902', 1, 1, 'Dente Feliz', '5541999990003', '5541999990003@s.whatsapp.net', 'Curitiba', 'Água Verde', 'dentista', 4.6, 80, 'Dentista', 75, 'enviado', 1,
   '2026-10-14 09:00-03', '2026-10-12 09:40-03', NULL, '2026-10-12 09:40-03', '2026-10-09 09:00-03', '2027-01-10'),
  ('PX-EEEEE', 'CMP-0901', 'CJ-0901', 'AN-0901', 1, 1, 'Orto Mais', '5541999990004', '5541999990004@s.whatsapp.net', 'Curitiba', 'Portão', 'dentista', 4.9, 200, 'Ortodontista', 90, 'respondeu', 1,
   NULL, '2026-10-13 10:00-03', '2026-10-13 10:20-03', '2026-10-13 10:20-03', '2026-10-09 09:00-03', '2027-04-11'),
  ('PX-FFFFF', 'CMP-0901', 'CJ-0901', NULL, NULL, 1, 'Clínica Revisar', '5541999990005', '', 'Curitiba', '', 'dentista', 4.1, 15, 'Dentista', 55, 'para_aprovar', 0, NULL, NULL, NULL, NULL, '2026-10-13 09:00-03', '2027-01-11'),
  ('PX-GGGGG', 'CMP-0901', 'CJ-0901', NULL, NULL, 1, 'Já é Cliente', '5541999990009', '', 'Curitiba', '', 'dentista', 4.7, 90, 'Dentista', 95, 'na_fila', 0, NULL, NULL, NULL, NULL, '2026-10-13 09:00-03', '2027-01-11');
INSERT INTO prosp_mensagens (lead_id, campanha_id, conjunto_id, anuncio_id, anuncio_versao, numero_id, direcao, autor, dia, hora, nicho, cidade, texto, situacao, evolution_id, criada_em) VALUES
  ('PX-DDDDD', 'CMP-0901', 'CJ-0901', 'AN-0902', 1, 1, 'saiu', 'disparo', '2026-10-12', 9, 'dentista', 'Curitiba', 'Olá, Dente Feliz! ...', 'enviada', 'EVO-D1', '2026-10-12 09:40-03'),
  ('PX-EEEEE', 'CMP-0901', 'CJ-0901', 'AN-0901', 1, 1, 'saiu', 'disparo', '2026-10-13', 10, 'dentista', 'Curitiba', 'Oi! Aqui é a assistente virtual da RXSync...', 'enviada', 'EVO-E1', '2026-10-13 10:00-03'),
  ('PX-EEEEE', 'CMP-0901', 'CJ-0901', 'AN-0901', 1, 1, 'entrou', 'lead', '2026-10-13', 10, 'dentista', 'Curitiba', 'Quanto custa?', 'recebida', 'EVO-E2', '2026-10-13 10:20-03');
INSERT INTO prosp_sinais (workflow, em) VALUES ('52', '2026-10-14 10:25-03'), ('53', '2026-10-14 03:40-03') ON CONFLICT (workflow) DO UPDATE SET em = EXCLUDED.em;
