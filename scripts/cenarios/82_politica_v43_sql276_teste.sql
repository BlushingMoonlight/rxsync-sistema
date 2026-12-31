-- Teste do sql/276 (DEC-487): a Política v43 e o CRM dos leads ligado com a Maria. Num banco LOCAL com tudo aplicado (o
-- banco-modelo dos cenários), rodado da raiz do repositório (o \i). Tudo numa transação desfeita no fim; só dados inventados.
-- Confere: as duas ordens de publicar (o banco antes da página e a página antes do banco) não quebram criar a conta nem o teste ao
-- vivo; ao ligar, a clínica com contrato fica igual, para ela e para a Maria, e nada entra nas filas de envio; com as duas chaves
-- ligadas, a chave errada é recusada, quem veio e quem foi procurado entram, e o "pare" apaga na hora.
-- Uso: psql -v ON_ERROR_STOP=1 -d <banco de teste> -f scripts/cenarios/82_politica_v43_sql276_teste.sql
BEGIN;
SET client_min_messages = warning;
CREATE FUNCTION pg_temp.ok(p boolean, p_msg text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN IF NOT COALESCE(p, false) THEN RAISE EXCEPTION 'ERRO: %', p_msg; END IF; RAISE WARNING 'ok: %', p_msg; END $$;
CREATE FUNCTION pg_temp.conta(p_n text, p_politica text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE r jsonb; v_email text := 'conta' || p_n || '@clinica-t276.test';
BEGIN
  r := rx_conta('conta_pedir', jsonb_build_object('nome', 'Pessoa Inventada', 'email', v_email, 'whatsapp', '4199999320' || p_n, 'aceite', true,
         'versao_termos', rx_termos_vigente()->>'versao', 'versao_politica', p_politica), '9.9.7.' || p_n, 'iPhone · Safari');
  RETURN (SELECT aceite->>'versao_politica' FROM conta_codigos WHERE email_hash = rx_central_sha(v_email) ORDER BY id DESC LIMIT 1);
END $$;
CREATE FUNCTION pg_temp.ao_vivo(p_n text, p_politica text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v_id text;
BEGIN
  SELECT id INTO v_id FROM rx_mini_teste_criar('554198412590' || p_n, '', 'nao_disse', '["Dra. Helena"]', '{"clinica": "Clínica Vila Modelo", "areas": []}', '{}',
    'https://rxsync.com.br/', '200.1.2.' || p_n, jsonb_build_object('aceite', 'SIM', 'texto', 'o texto', 'politica', p_politica), 'Ana Beatriz');
  RETURN (SELECT 'aceite ' || aceite_whatsapp || ' versão ' || aceite_whatsapp_politica FROM mini_teste WHERE id::text = v_id);
END $$;
CREATE FUNCTION pg_temp.m(p_tipo text, p_lead text, p_dados jsonb, p_pessoa jsonb DEFAULT NULL, p_chave text DEFAULT repeat('e', 40)) RETURNS jsonb LANGUAGE sql AS $$
  SELECT rx_crm_receber(p_chave, jsonb_strip_nulls(jsonb_build_object('versao', 1, 'tipo', p_tipo, 'evento_id', gen_random_uuid(), 'ocorrido_em', to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), 'lead', p_lead, 'pessoa', p_pessoa)) || jsonb_build_object('dados', p_dados)) $$;
CREATE FUNCTION pg_temp.pare(p_ref text) RETURNS text LANGUAGE sql AS $$
  SELECT rx_maria_pessoa_saiu(repeat('e', 40), jsonb_build_object('versao', 1, 'tipo', 'pessoa.saiu', 'evento_id', gen_random_uuid(), 'ocorrido_em', to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), 'ref_externa', p_ref,
    'pessoa', jsonb_build_object('telefone_hmac', repeat('0', 64)), 'dados', '{"motivo": "pare"}'::jsonb))->>'codigo' $$;
-- Tudo o que sai para alguém: o WhatsApp das clínicas, os e-mails e os avisos internos. A maria_saida fica à parte: só o crm.mudou pode entrar.
CREATE FUNCTION pg_temp.saidas() RETURNS text LANGUAGE sql AS $$
  SELECT concat_ws(' ', (SELECT count(*) FROM api_envios), (SELECT count(*) FROM relacionamento_envios), (SELECT count(*) FROM emails_saida), (SELECT count(*) FROM avisos_saida),
    (SELECT count(*) FROM central_avisos), (SELECT count(*) FROM conversas_envios), (SELECT count(*) FROM uso_mensagens), (SELECT count(*) FROM maria_saida WHERE tipo NOT LIKE 'crm.%')) $$;
CREATE FUNCTION pg_temp.clinicas() RETURNS text LANGUAGE sql AS $$
  SELECT string_agg(md5(c::text) || (rx_crm_no_estado('clinica', c.cliente_id) - 'consultado_em')::text, '|' ORDER BY c.cliente_id) FROM cadastro c WHERE c.cliente_id LIKE 'CLI-T276%' $$;

DELETE FROM maria_saida; DELETE FROM maria_bloqueados; DELETE FROM mini_teste; DELETE FROM pedidos_demonstracao; DELETE FROM cadastro;
INSERT INTO config_segredos (nome, valor) VALUES ('maria_saida_chave_sha256', encode(sha256(convert_to(repeat('e', 40), 'UTF8')), 'hex')), ('maria_estado_chave_sha256', encode(sha256(convert_to(repeat('l', 40), 'UTF8')), 'hex'))
  ON CONFLICT (nome) DO UPDATE SET valor = EXCLUDED.valor;

-- ---------- 1) o banco antes do sql/276: a v42, a tela do CRM já ligada e a Maria desligada
CREATE OR REPLACE FUNCTION rx_politica_vigente() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('versao', '2026-12-v42', 'aceitas', '["2026-12-v41", "2026-12-v42"]'::jsonb) $$;
UPDATE central_config SET valor = CASE chave WHEN 'tela_leads_crm' THEN 'SIM' ELSE 'NAO' END WHERE chave IN ('tela_leads_crm', 'crm_maria', 'crm_procurados');
SELECT pg_temp.ok(pg_temp.conta('1', '2026-12-v43') = '2026-12-v42', 'a página nova com o banco velho: a conta é criada, mas o registro fica com a v42');
SELECT pg_temp.ok(pg_temp.ao_vivo('1', '2026-12-v43') = 'aceite true versão ', 'e o teste ao vivo começa, mas sem a versão: por isso o banco entra primeiro');

INSERT INTO cadastro (cliente_id, status, ativo, modalidade, plano, valor_mensal, data_aceite, data_golive, trial_fim, asaas_ultimo_pagamento, telefone, email, _nome_fantasia, representante_nome) VALUES
 ('CLI-T276A', 'Ativo', 'SIM', 'contratado', 'Essencial', '299', '2026-11-01', '2026-11-02', '', to_char(rx_central_hoje(), 'YYYY-MM-DD'), '00900000410', 'a@exemplo.com.br', 'Monte Claro', 'Ana'),
 ('CLI-T276B', 'Em teste', 'SIM', 'teste', 'Essencial', '299', to_char(rx_central_hoje() - 2, 'YYYY-MM-DD'), to_char(rx_central_hoje() - 2, 'YYYY-MM-DD'), to_char(rx_central_hoje() + 5, 'YYYY-MM-DD'), '', '00900000411', 'b@exemplo.com.br', 'Pé de Vento', 'Lúcia');
INSERT INTO pedidos_demonstracao (id, nome, clinica, email, telefone) VALUES (2761, 'Otto', 'Clínica Boa Vereda', 'otto@exemplo.com.br', '00900000401'), (2762, 'Nina', 'Pedra Clara', 'nina@exemplo.com.br', '00900000402');
INSERT INTO maria_saida (tipo, ref_externa, estado) VALUES ('formulario.enviado', '2761', 'entregue'), ('teste.acabando', 'CLI-T276B', 'entregue'), ('cliente.golive', 'CLI-T276A', 'entregue')
  ON CONFLICT DO NOTHING;
DELETE FROM mini_teste;
SELECT rx_crm_sincronizar();
CREATE TEMP TABLE antes AS SELECT pg_temp.clinicas() AS clinicas, pg_temp.saidas() AS saidas;
SELECT pg_temp.ok((SELECT clinicas ~ 'etapa_codigo' FROM antes), 'as clínicas respondem à Maria antes de ligar');

-- ---------- 2) o sql/276, duas vezes (pode rodar de novo), e os sql/285 e sql/307, que vieram depois e recriam as mesmas funções
SET CONSTRAINTS ALL IMMEDIATE;
DROP FUNCTION rx_crm_lista(); DROP FUNCTION rx_crm_pessoas(bigint);
\i sql/276_politica_v43_e_contatos_procurados.sql
\i sql/276_politica_v43_e_contatos_procurados.sql
\i sql/285_quadro_dos_leads_e_clientes.sql
\i sql/307_saida_atrasada_so_o_de_antes.sql
SELECT pg_temp.ok((SELECT string_agg(valor, '' ORDER BY chave) FROM central_config WHERE chave IN ('crm_maria', 'crm_procurados')) = 'SIMSIM', 'as duas chaves ligadas');

-- ---------- 3) ligar não mexe em clínica nem manda mensagem
UPDATE crm_rodada SET em = NULL; SELECT rx_crm_rodada();
SELECT pg_temp.ok((SELECT clinicas FROM antes) = pg_temp.clinicas(), 'o cadastro das clínicas e o que a Maria lê delas ficam iguais');
SELECT pg_temp.ok((SELECT saidas FROM antes) = pg_temp.saidas(), 'nenhum WhatsApp, e-mail nem aviso entra em fila ao ligar');
SELECT pg_temp.ok((SELECT count(*) > 0 AND bool_and(tipo = 'crm.mudou' AND corpo::text !~ '0090000|exemplo\.com|Otto|Ana|Lúcia') FROM maria_saida WHERE tipo LIKE 'crm.%'), 'à Maria vai só o retrato de quem ela já conhece, sem nome nem contato');

-- ---------- 4) a API com as duas ligadas
SELECT pg_temp.ok(pg_temp.m('crm.contato', NULL, '{"origem": "escreveu_primeiro", "base_legal": "pedido_do_titular"}', '{"telefone": "5500900000421"}', repeat('x', 40))->>'codigo' = '401'
  AND rx_crm_agenda(repeat('e', 40), '{"tipo": "conferir"}')->>'codigo' = '401' AND rx_crm_agenda(NULL, '{"tipo": "conferir"}')->>'codigo' = '401', 'a chave errada, a de escrita na leitura e a vazia: recusadas');
CREATE TEMP TABLE r AS SELECT pg_temp.m('crm.contato', NULL, '{"origem": "escreveu_primeiro", "base_legal": "pedido_do_titular"}', '{"telefone": "5500900000421", "nome": "Joana"}') AS veio,
  pg_temp.m('crm.contato', NULL, '{"origem": "procurada", "origem_detalhe": "google", "base_legal": "legitimo_interesse"}', '{"telefone": "5500900000422", "nome": "Irene", "clinica": "Rio Manso", "cidade": "Vila Exemplo"}') AS procurada;
SELECT pg_temp.ok((SELECT veio->>'codigo' || ' ' || (veio #>> '{corpo,retrato,etapa_codigo}') || ', ' || (procurada->>'codigo') || ' ' || (procurada #>> '{corpo,retrato,etapa_codigo}') FROM r) = '202 chegou, 202 procurado', 'quem veio e quem foi procurado entram');
SELECT pg_temp.ok((SELECT count(*) FROM crm_recebidos) = 2 AND (SELECT count(*) FROM crm_leads WHERE da_maria) = 2, 'o que a conferência depois de ligar mostra');

-- ---------- 5) o "pare" apaga na hora
SELECT pg_temp.ok((SELECT pg_temp.pare(veio #>> '{corpo,lead}') || pg_temp.pare(procurada #>> '{corpo,lead}') FROM r) || pg_temp.pare('2762') = '202202202', 'o "pare" dos três é aceito');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM crm_leads WHERE da_maria OR chave = 't5500900000402') AND (SELECT nome || clinica || email || telefone FROM pedidos_demonstracao WHERE id = 2762) = '', 'na mesma hora saem o lead e o contato do site, sem esperar a rodada');
SELECT pg_temp.ok((SELECT count(*) FROM maria_bloqueados WHERE valor ~ '0090000') = 0 AND rx_maria_bloqueado(NULL, '5500900000422') AND (SELECT procurada IS NOT NULL FROM r)
  AND pg_temp.m('crm.contato', NULL, '{"origem": "procurada", "base_legal": "legitimo_interesse"}', '{"telefone": "5500900000422", "nome": "Irene"}')->>'codigo' = '410', 'fica só o código que não deixa ler o número, e ela não entra de novo');
SELECT pg_temp.ok(pg_temp.pare('CLI-T276A') = '202' AND (SELECT telefone || email || _nome_fantasia FROM cadastro WHERE cliente_id = 'CLI-T276A') = '00900000410a@exemplo.com.brMonte Claro', 'o "pare" de quem tem contrato não apaga o cadastro');
SELECT pg_temp.ok((SELECT saidas FROM antes) = pg_temp.saidas(), 'e nada disso manda mensagem');

-- ---------- 6) o "pare" de um não alcança o outro, mesmo com o e-mail dele
CREATE FUNCTION pg_temp.lead(p_tel text) RETURNS crm_leads LANGUAGE sql AS $$ SELECT l FROM crm_leads l WHERE l.chave = 't55' || p_tel $$;
INSERT INTO cadastro (cliente_id, status, ativo, telefone, email, representante_nome, _nome_fantasia) VALUES ('CLI-T276C', 'Lead sem aceite', 'NAO', '00900000430', 'clinica@exemplo.com.br', 'Dra. Vera', 'Clínica Serra Azul');
INSERT INTO pedidos_demonstracao (id, criado_em, nome, clinica, email, telefone) VALUES
 (2763, now() - interval '2 hours', 'Dra. Vera', 'Clínica Serra Azul', 'clinica@exemplo.com.br', '00900000430'),
 (2764, now() - interval '1 hour', 'Rosa', 'Clínica Serra Azul', 'clinica@exemplo.com.br', '00900000431');
-- como o sql/273 deixava: os dois números numa linha só
INSERT INTO crm_leads (chave, refs, origem, base_legal, veio_sozinha) VALUES ('t5500900000430', ARRAY['c-CLI-T276C', 'p-2763', 'p-2764'], 'demonstracao', 'pedido_do_titular', true);
SELECT rx_crm_sincronizar();
INSERT INTO crm_atividades (lead_id, quem, o_que, texto) VALUES (((pg_temp.lead('00900000430')).id), 'jean', 'nota', 'Prefere de manhã.');
SELECT pg_temp.ok((pg_temp.lead('00900000430')).refs = ARRAY['c-CLI-T276C', 'p-2763'] AND (pg_temp.lead('00900000431')).refs = ARRAY['p-2764'] AND (pg_temp.lead('00900000431')).junto_de = (pg_temp.lead('00900000430')).id
  AND (SELECT string_agg(p.nome || ' ' || p.telefone, ', ' ORDER BY p.telefone) FROM rx_crm_pessoas() p WHERE p.email = 'clinica@exemplo.com.br') = 'Dra. Vera 00900000430, Rosa 00900000431', 'o mesmo e-mail com dois números: duas pessoas, cada uma com o nome e o número dela, contadas como uma clínica');
CREATE TEMP TABLE doutora AS SELECT (pg_temp.lead('00900000430')).codigo AS lead;
SELECT pg_temp.ok(pg_temp.pare('2764') = '202', 'o "pare" é aceito');
SELECT pg_temp.ok((SELECT nome || email || telefone FROM pedidos_demonstracao WHERE id = 2764) = '' AND rx_maria_bloqueado(NULL, '00900000431') AND (pg_temp.lead('00900000431')).id IS NULL, 'a secretária diz "pare": o pedido dela sai na hora');
SELECT pg_temp.ok((SELECT nome || telefone FROM pedidos_demonstracao WHERE id = 2763) = 'Dra. Vera00900000430' AND (SELECT status || representante_nome FROM cadastro WHERE cliente_id = 'CLI-T276C') = 'Lead sem aceiteDra. Vera'
  AND NOT rx_maria_bloqueado('2763', '00900000430') AND NOT rx_maria_bloqueado('CLI-T276C', NULL) AND (pg_temp.lead('00900000430')).codigo = (SELECT lead FROM doutora) AND NOT (pg_temp.lead('00900000430')).so_jean
  AND EXISTS (SELECT 1 FROM crm_atividades WHERE texto = 'Prefere de manhã.'), 'o pedido, o cadastro parado, o lead e a anotação da doutora ficam, e ela não é bloqueada');
-- a mesma coisa pelo código LEAD-, e quem volta com o número bloqueado e o e-mail da outra
INSERT INTO pedidos_demonstracao (id, criado_em, nome, email, telefone) VALUES (2765, now(), 'Rosa', 'clinica@exemplo.com.br', '00900000431'), (2766, now(), 'Rui', 'clinica@exemplo.com.br', '00900000432');
UPDATE maria_bloqueados SET desde = now() - interval '1 minute' WHERE valor IN ('2764', rx_maria_telefone_sha('00900000431'));
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((pg_temp.lead('00900000431')).so_jean AND NOT (pg_temp.lead('00900000430')).so_jean, 'quem pediu para parar e volta com o e-mail da doutora fica só para o Jean; ela, não');
SELECT pg_temp.ok(pg_temp.pare((pg_temp.lead('00900000432')).codigo) = '202', 'o "pare" é aceito');
SELECT pg_temp.ok((SELECT telefone FROM pedidos_demonstracao WHERE id = 2766) = '' AND (pg_temp.lead('00900000430')).codigo = (SELECT lead FROM doutora) AND NOT rx_maria_bloqueado(NULL, '00900000430'), 'pelo código LEAD- também');
-- pela Central: "Pediu para não chamar"
SELECT pg_temp.ok(rx_crm_esquecer((pg_temp.lead('00900000431')).id, 'pare', 'jean'), 'o "pare" é aceito');
SELECT pg_temp.ok((SELECT telefone FROM pedidos_demonstracao WHERE id = 2765) = '' AND (SELECT telefone FROM pedidos_demonstracao WHERE id = 2763) <> '', 'e pela Central');
-- uma linha com as fontes de dois números, se um dia houver: sai só o que é de quem pediu, e o outro volta com o lead dele
INSERT INTO pedidos_demonstracao (id, nome, email, telefone) VALUES (2767, 'Ivo', 'clinica@exemplo.com.br', '00900000433');
UPDATE crm_leads SET refs = refs || 'p-2767'::text WHERE id = (pg_temp.lead('00900000430')).id;
SELECT rx_crm_esquecer((pg_temp.lead('00900000430')).id, 'pare', 'maria', '2767', '00900000433'); SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT telefone FROM pedidos_demonstracao WHERE id = 2767) = '' AND (SELECT telefone FROM pedidos_demonstracao WHERE id = 2763) <> '' AND NOT rx_maria_bloqueado('2763', '00900000430') AND (pg_temp.lead('00900000430')).refs = ARRAY['c-CLI-T276C', 'p-2763'], 'as fontes do outro número são soltas e ganham o lead delas');

-- ---------- 7) um terceiro com o e-mail de uma clínica com contrato
INSERT INTO cadastro (cliente_id, status, ativo, modalidade, plano, valor_mensal, data_aceite, data_golive, asaas_ultimo_pagamento, telefone, email, _nome_fantasia, representante_nome) VALUES
 ('CLI-T276D', 'Ativo', 'SIM', 'contratado', 'Essencial', '299', '2026-11-01', '2026-11-02', to_char(rx_central_hoje(), 'YYYY-MM-DD'), '00900000440', 'contrato@exemplo.com.br', 'Rio Claro', 'Célia');
INSERT INTO pedidos_demonstracao (id, nome, email, telefone) VALUES (2768, 'Terceiro', 'contrato@exemplo.com.br', '00900000441');
INSERT INTO maria_saida (tipo, ref_externa, corpo) VALUES ('whatsapp.caiu', 'CLI-T276D', '{"pessoa": {"telefone": "5500900000440"}}'), ('formulario.enviado', '2768', '{"pessoa": {"telefone": "5500900000441"}}')
  ON CONFLICT (tipo, ref_externa, ocorrencia) DO UPDATE SET estado = 'pendente', corpo = EXCLUDED.corpo;
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT chave || ' ' || cardinality(refs) FROM crm_leads WHERE cliente_id = 'CLI-T276D') = 't5500900000440 0' AND (pg_temp.lead('00900000441')).cliente_id IS NULL, 'o pedido do terceiro não vira a linha da clínica');
SELECT pg_temp.ok(pg_temp.pare('2768') = '202', 'o "pare" é aceito');
SELECT pg_temp.ok(NOT rx_maria_bloqueado('CLI-T276D', '00900000440') AND (SELECT estado FROM maria_saida WHERE tipo = 'whatsapp.caiu' AND ref_externa = 'CLI-T276D') = 'pendente'
  AND (SELECT NOT so_jean AND dono = 'maria' FROM crm_leads WHERE cliente_id = 'CLI-T276D') AND (SELECT telefone FROM cadastro WHERE cliente_id = 'CLI-T276D') = '00900000440', 'a clínica não é bloqueada, não perde o aviso da fila e segue com a Maria');
SELECT pg_temp.ok((SELECT estado FROM maria_saida WHERE tipo = 'formulario.enviado' AND ref_externa = '2768') = 'saiu' AND (SELECT email FROM pedidos_demonstracao WHERE id = 2768) = '', 'e o terceiro sai');
SELECT pg_temp.ok(pg_temp.pare('CLI-T276D') = '202', 'o "pare" é aceito');
SELECT pg_temp.ok(rx_maria_bloqueado('CLI-T276D', NULL) AND (SELECT estado FROM maria_saida WHERE tipo = 'whatsapp.caiu' AND ref_externa = 'CLI-T276D') = 'saiu' AND (SELECT so_jean FROM crm_leads WHERE cliente_id = 'CLI-T276D'), 'quando é a própria clínica que pede, vale para ela');

-- ---------- 8) o mesmo número com e sem o 9 é a mesma pessoa
INSERT INTO pedidos_demonstracao (id, nome, email, telefone) VALUES (2769, 'Lia', 'lia@exemplo.com.br', '00987650450'), (2770, 'Lia', 'outro@exemplo.com.br', '0087650450');
SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((SELECT count(*) FROM crm_leads WHERE refs && ARRAY['p-2769', 'p-2770']) = 1, 'com e sem o 9: uma linha só');
SELECT pg_temp.ok(pg_temp.pare('2770') = '202', 'o "pare" é aceito');
SELECT pg_temp.ok((SELECT string_agg(nome || email || telefone, '') FROM pedidos_demonstracao WHERE id IN (2769, 2770)) = ''
  AND rx_maria_bloqueado(NULL, '00987650450') AND rx_maria_bloqueado(NULL, '0087650450'), 'o "pare" de um alcança os dois pedidos e bloqueia as duas formas');

-- ---------- 9) o cadastro parado sai inteiro
INSERT INTO cadastro (cliente_id, status, ativo, telefone, email, representante_nome, _nome_fantasia, _cep, _logradouro, _cidade, descricao_curta, servicos, ip_aceite, _user_agent, aceite_whatsapp, aceite_whatsapp_texto)
VALUES ('CLI-T276E', 'Lead sem aceite', 'NAO', '00900000460', 'eva@exemplo.com.br', 'Eva', 'Clínica do Lago', '00000-000', 'Rua Inventada', 'Vila Exemplo', 'Clínica pequena', 'Consulta', '10.0.0.9', 'iPhone', 'SIM', 'o texto');
SELECT pg_temp.ok(pg_temp.pare('CLI-T276E') = '202', 'o "pare" é aceito');
SELECT pg_temp.ok((SELECT c.status = 'Dados apagados' AND c.descricao_curta || c.servicos || c.aceite_whatsapp || c.aceite_whatsapp_texto = ''
    AND NOT EXISTS (SELECT 1 FROM jsonb_each_text(to_jsonb(c)) x WHERE x.key = ANY (rx_cadastro_campos_pessoais()) AND x.value <> '') FROM cadastro c WHERE cliente_id = 'CLI-T276E'), 'o "pare" apaga também o CEP, a rua, a cidade, a descrição e o IP do aceite');

-- ---------- 10) as anotações saem junto com o pedido, também de quem a Maria registrou
INSERT INTO pedidos_demonstracao (id, nome, email, telefone) VALUES (2771, 'Gil', 'gil@exemplo.com.br', '00900000470'), (2772, 'Mara', 'mara@exemplo.com.br', '00900000472');
INSERT INTO mini_teste (telefone, clinica, especialidade, n_msgs, nome) VALUES ('00900000471', '', 'odontologia', 3, 'Bia');
SELECT pg_temp.m('crm.contato', NULL, '{"origem": "escreveu_primeiro", "base_legal": "pedido_do_titular"}', '{"telefone": "5500900000473", "nome": "Téo"}');
SELECT rx_crm_sincronizar();
INSERT INTO pedidos_demonstracao (id, nome, email, telefone) VALUES (2773, 'Téo', 'teo@exemplo.com.br', '00900000473');
SELECT pg_temp.m('crm.contato', NULL, '{"origem": "demonstracao", "base_legal": "pedido_do_titular", "ref_externa": "2771"}', '{"telefone": "5500900000470", "nome": "Gil"}');
SELECT pg_temp.m('crm.contato', NULL, '{"origem": "teste_ao_vivo", "base_legal": "pedido_do_titular"}', '{"telefone": "5500900000471", "nome": "Bia"}');
INSERT INTO crm_atividades (lead_id, quem, o_que, texto) SELECT id, 'jean', 'nota', 'Nota de ' || chave FROM crm_leads WHERE chave ~ '90000047[0-3]$';
SELECT pg_temp.ok((SELECT count(*) FROM crm_leads WHERE da_maria AND do_site AND chave ~ '90000047[013]$') = 3 AND (SELECT count(*) FROM crm_atividades WHERE texto LIKE 'Nota de %') = 4, 'os quatro com anotação, três registrados pela Maria');
DELETE FROM pedidos_demonstracao WHERE id IN (2771, 2773); DELETE FROM mini_teste WHERE telefone = '00900000471';   -- o prazo de cada um, pelo 03
SELECT rx_crm_limpar();
SELECT pg_temp.ok((pg_temp.lead('00900000470')).id IS NULL AND (pg_temp.lead('00900000471')).id IS NULL AND (SELECT string_agg(texto, '') FROM crm_atividades WHERE texto LIKE 'Nota de %') = 'Nota de t5500900000472', 'o pedido e o teste ao vivo levam o nome, o número e a anotação; a de quem ainda tem pedido fica');
SELECT pg_temp.ok((pg_temp.lead('00900000473')).nome = 'Téo' AND NOT (pg_temp.lead('00900000473')).do_site, 'quem já falava com a Maria antes do pedido fica pelos 6 meses dela, sem a anotação');
DELETE FROM pedidos_demonstracao WHERE id = 2772; SELECT rx_crm_sincronizar();
SELECT pg_temp.ok((pg_temp.lead('00900000472')).id IS NULL AND (pg_temp.lead('00900000473')).id IS NOT NULL, 'a rodada faz o mesmo');
DELETE FROM mini_teste;

-- ---------- 11) o intervalo certo: o banco novo com a página velha, e depois com a nova
SELECT pg_temp.ok(pg_temp.conta('2', '2026-12-v42') = '2026-12-v42' AND pg_temp.conta('3', '2026-12-v43') = '2026-12-v43', 'o banco novo com a página velha, e com a nova: a conta guarda a versão que a pessoa viu');
SELECT pg_temp.ok(pg_temp.ao_vivo('2', '2026-12-v42') = 'aceite true versão 2026-12-v42' AND pg_temp.ao_vivo('3', '2026-12-v43') = 'aceite true versão 2026-12-v43', 'e o teste ao vivo também');
ROLLBACK;
