SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/298 · O mínimo de avisos ao Jean (DEC-520; pedido do Jean de 30/12/2026).
-- O que é:
--   1) rx_aviso_tipos: a lista única dos tipos de aviso, cada um com a rota: "agora" (alguém fica parado sem o Jean: a
--      Maria chama no WhatsApp, uma vez), "emergencia" (a Maria não pode avisar: e-mail), "guardar" (só na Central) e
--      "tecnico" (só na Central, para o Claude). rx_aviso_rota(tipo) lê a lista; o tipo que ninguém classificou é "guardar",
--      e o verificar.mjs acusa. rx_aviso_pede_acao passa a ser "agora" e "emergencia": o resto nasce lido;
--   2) rx_aviso_do_02: o que o workflow 02 chama; grava o aviso e diz se toca o aparelho e se manda o e-mail de hoje;
--   3) a chave aviso_negocio (central_config), que nasce NAO. Desligada, o "agora" segue o caminho de hoje. Ligada (SIM),
--      vai à Maria como o evento aviso.negocio, na fila maria_saida (o 44), sem repetir em 24 horas;
--   4) aviso_saida e rx_emergencia_lote: a fila do e-mail de emergência, que o workflow 01 manda. Entram nela a emergência, o
--      aviso que a Maria recusou ou não confirmou em 10 minutos e o contato novo que não chegou a ela em 10 minutos;
--   5) rx_lead_email_cota: com a Maria recebendo, o cadastro, o pedido e o teste não vão mais por e-mail; o teto de 30 por dia
--      e o e-mail que avisava dele saem;
--   6) o que já está guardado e não pede ação fica lido (nada é apagado).
-- Quem usa: os workflows 01, 02, 20, 40, 41, 44 e 45 e os SQL que gravam aviso direto (pelo gatilho).
-- Pode rodar de novo: sim. Apaga dado: só a chave leads_email_teto e o contador do dia dela.
-- =====================================================================================================================
SET client_min_messages = warning;

-- ============================================================ 1) a regra, num lugar só
-- aviso: em "agora", o nome no contrato com a Maria (vazio = ela não tem esse aviso: vai por e-mail); em "emergencia", o grupo
--   (os do mesmo grupo não repetem o e-mail em 24 horas; "cada" = cada aviso é
--   um caso, e todos vão; "-" = o e-mail já sai de outro workflow).
-- evento: o evento próprio que a Maria já recebe sobre o mesmo fato (não vai outro).
-- decidir: o que fazer, até 200 letras, texto fixo: nunca frase de paciente nem de cliente.
CREATE OR REPLACE FUNCTION rx_aviso_tipos() RETURNS TABLE (tipo text, rota text, aviso text, evento text, titulo text, decidir text) LANGUAGE sql IMMUTABLE AS $$
  VALUES
  -- agora: dinheiro
  ('atraso_30_dias', 'agora', 'atraso_30_dias', '', '30 dias sem pagar', 'A clínica está há 30 dias sem pagar. Decida se encerra o contrato ou espera.'),
  ('valor_divergente', 'agora', 'pagamento_diferente', '', 'Pagamento com valor diferente', 'Entrou um pagamento com valor diferente do esperado, e ele não foi dado como pago. Confira no Asaas e na Central.'),
  ('pagamento_nao_identificado', 'agora', 'pagamento_sem_dono', '', 'Pagamento sem dono', 'Entrou um pagamento de um cliente que não está no cadastro. Veja no Asaas de quem é.'),
  ('cobranca_faltam_dados', 'agora', 'cobranca_falhou', '', 'Cobrança que não saiu', 'A cobrança não saiu porque falta dado no cadastro. Veja o que falta na ficha da clínica, na Central.'),
  ('cobranca_incompleta', 'agora', 'cobranca_falhou', '', 'Cobrança pela metade', 'A cobrança começou e não terminou no Asaas. Confira lá o que foi criado.'),
  -- agora: cliente parado
  ('whatsapp_caiu', 'agora', '', 'whatsapp.caiu', 'WhatsApp de uma clínica fora do ar', 'O WhatsApp da clínica caiu, e a assistente não atende. Ajude a clínica a conectar de novo.'),
  ('whatsapp_sem_codigo', 'agora', 'whatsapp_sem_codigo', '', 'O código do WhatsApp não apareceu', 'A clínica tocou em Reconectar e o código não veio. O painel prometeu que a RXSync fala com ela.'),
  ('calada', 'agora', 'assistente_calada', '', 'A assistente ficou calada', 'Um paciente escreveu e a assistente não respondeu. Veja o motivo em Avisos, na Central.'),
  ('calada_inativa', 'agora', 'assistente_calada', '', 'A assistente está parada, e chegou paciente', 'Um paciente escreveu e a assistente está parada. Veja em Avisos quem pausou e se a clínica retoma sozinha.'),
  ('calada_atribuida', 'agora', 'assistente_calada', '', 'Paciente numa conversa com alguém da equipe', 'Um paciente escreveu numa conversa atribuída a alguém da equipe, e a assistente não responde. Confira se era para ser assim.'),
  ('calada_caixa_trocada', 'agora', 'assistente_calada', '', 'A assistente atende só no teste', 'Um paciente escreveu e a assistente está atendendo só no teste. Peça à clínica para tocar em "Voltar" no painel.'),
  ('calada_sem_clinica', 'agora', 'assistente_calada', '', 'Paciente numa caixa sem clínica', 'Um paciente escreveu numa caixa que não é de nenhuma clínica. Veja o número da caixa em Avisos, na Central.'),
  ('golive_parado', 'agora', 'assistente_calada', '', 'A clínica não entrou no ar', 'A clínica conectou o WhatsApp e não entrou no ar. Veja o motivo em Avisos, na Central.'),
  ('numero_reservado', 'agora', 'assistente_calada', '', 'A clínica não entra no ar com esse número', 'A clínica conectou um número reservado da RXSync e não entra no ar. Peça para conectar o número dela.'),
  ('teste_volta_sem_dia', 'agora', 'assistente_calada', '', 'O teste da clínica não começa', 'O teste não começa a contar: a agenda não tem dia de atendimento em 60 dias. Confira a grade com a clínica.'),
  ('falha_cliente', 'agora', 'assistente_calada', '', 'Uma falha pode ter deixado cliente sem resposta', 'Uma parte do atendimento ou da conexão falhou, e alguém pode ter ficado sem resposta. O Claude conserta; veja em Avisos.'),
  ('falha_cobranca', 'agora', 'cobranca_falhou', '', 'A cobrança falhou', 'Uma parte da cobrança falhou: pode haver clínica sem ser cobrada ou pagamento sem registro. O Claude conserta; veja em Avisos.'),
  ('email_cobranca_asaas', 'agora', 'cobranca_falhou', '', 'O e-mail de cobrança não mudou no Asaas', 'A clínica trocou o e-mail de cobrança, e no Asaas continua o antigo. Troque lá e toque em "Já troquei no Asaas", em Avisos.'),
  ('agenda_parada', 'agora', 'assistente_calada', '', 'A agenda ligada da clínica parou', 'O outro sistema de agenda recusou a chave da clínica, e a ligação parou até ela conectar de novo. Ajude a clínica a conectar.'),
  ('urgencia_nao_chegou', 'agora', 'urgencia_nao_entregue', '', 'Uma URGÊNCIA não chegou à clínica', 'URGÊNCIA: o aviso de um paciente não chegou à clínica. Avise a clínica agora, por outro meio.'),
  ('aviso_equipe_nao_chegou', 'agora', 'urgencia_nao_entregue', '', 'Um pedido de paciente não chegou à clínica', 'O recado de um paciente que pediu uma pessoa não chegou à clínica. Avise a clínica e confira o WhatsApp de avisos dela.'),
  ('pedido_cancelamento', 'agora', '', 'cliente.cancelamento', 'A clínica quer cancelar', 'A clínica confirmou o pedido de sair. Veja em Avisos, na Central, se há valor a combinar ou a devolver.'),
  ('ajuda_agenda', 'agora', 'pedido_agenda', '', 'A clínica pediu ajuda com a agenda', 'A clínica pediu ajuda para ligar a agenda dela. Fale com ela.'),
  ('pedido_assinatura', 'agora', 'pedido_assinatura', '', 'A clínica fez um pedido sobre a assinatura', 'A clínica escreveu um pedido sobre a assinatura. Leia em Avisos, na Central, e fale com ela.'),
  ('teste_quer_pagar', 'agora', 'teste_quer_pagar', '', 'Uma clínica em teste quer pagar', 'A clínica em teste pediu para pagar, e a cobrança está sendo criada. Confira na ficha dela, na Central.'),
  -- agora: venda
  ('teste_virou_contrato', 'agora', 'contrato_novo', '', 'O teste virou contrato', 'A clínica pagou, e o teste virou contrato. Não precisa fazer nada.'),
  ('pago_na_implantacao', 'agora', 'contrato_novo', '', 'Contrato pago', 'A clínica pagou ainda na implantação. Não precisa fazer nada.'),
  -- agora: segurança e IA parada
  ('central_tentativa', 'agora', 'central_tentativa', '', 'Alguém tentou entrar na Central', 'Alguém tentou entrar na Central e foi barrado. Se não foi você, use "Sair de todos os aparelhos" em Segurança.'),
  ('ia_reserva', 'agora', 'ia_parada', '', 'Acabou o crédito do Claude', 'Acabou o crédito da API do Claude, e as clínicas estão na reserva. Ponha crédito na conta da Anthropic.'),
  ('leitura_falhou_seguidas', 'agora', 'ia_parada', '', 'A leitura de áudios ou de arquivos parou', 'A leitura do que os pacientes mandam falhou várias vezes seguidas. Confira o crédito da conta da OpenAI.'),
  -- emergencia: a Maria não pode avisar, ou a cópia do banco atrasou
  ('chat_fora', 'emergencia', 'maria', '', 'O chat do site está fora do ar', 'Os pedidos do chat não chegam à Maria. O site mostra o formulário no lugar.'),
  ('chat_atrasado', 'emergencia', 'cada', '', 'Um pedido do chat não chegou à Maria', 'Responda você no WhatsApp da pessoa: o contato está na Central, em Leads.'),
  ('aviso_maria', 'emergencia', 'maria', '', 'A Maria não está recebendo os avisos da RXSync', 'Um aviso da RXSync não chegou à Maria. O Claude confere o que houve.'),
  ('chat_teto', 'emergencia', 'site', '', 'O chat do site bateu no limite', 'O chat do site passou do limite de pedidos por hora e mostra o formulário no lugar. Pode ser abuso.'),
  ('mini_teste_teto', 'emergencia', 'site', '', 'O teste do site bateu no limite', 'O teste ao vivo do site passou do limite do dia e parou de aceitar gente nova. Pode ser abuso.'),
  ('banco_fora', 'emergencia', 'banco', '', 'O banco da RXSync não respondeu', 'O cadastro do site ou a entrada do painel não funcionou porque o banco não respondeu. O Claude confere o que houve.'),
  ('pedido_demonstracao_teto', 'emergencia', 'site', '', 'Pedidos de demonstração demais', 'O site recebeu mais de 30 pedidos em uma hora, e os que passaram não foram guardados. Pode ser abuso.'),
  ('pedido_demonstracao_nao_gravado', 'emergencia', 'cada', '', 'Um pedido de demonstração não foi guardado', 'Um pedido feito no site não foi guardado. Veja o motivo em Avisos, na Central.'),
  ('copia_banco', 'emergencia', 'copia', '', 'A cópia de segurança do banco atrasou', 'A cópia do banco está atrasada ou parada. O Claude confere o que houve.'),
  ('aviso_teste', 'emergencia', 'cada', '', 'Alerta de teste', 'É o teste que você pediu na Central. O e-mail de emergência está funcionando.'),
  ('pedido_chat_equipe', 'emergencia', '-', '', 'Pedido do chat com a Maria fora', 'O 45 já manda este e-mail, com o código do pedido.'),
  -- guardar: dinheiro
  ('pagamento_atrasado', 'guardar', '', '', '', ''), ('atraso_na_implantacao', 'guardar', '', '', '', ''), ('aviso_suspensao', 'guardar', '', '', '', ''),
  ('aviso_suspensao_nao_saiu', 'guardar', '', '', '', ''), ('suspenso', 'guardar', '', '', '', ''), ('valor_nao_atualizado', 'guardar', '', '', '', ''),
  ('recancelamento_falhou', 'guardar', '', '', '', ''), ('recancelado', 'guardar', '', '', '', ''), ('pedido_asaas_falhou', 'guardar', '', '', '', ''),
  ('nota_fiscal_erro', 'guardar', '', '', '', ''), ('estorno', 'guardar', '', '', '', ''), ('pago_em_dobro', 'guardar', '', '', '', ''),
  ('email_nao_saiu', 'guardar', '', '', '', ''), ('email_mes_gratis', 'guardar', '', '', '', ''), ('indicacao_conferir', 'guardar', '', '', '', ''),
  ('indicacao_volume', 'guardar', '', '', '', ''), ('indicacao_movimento', 'guardar', '', '', '', ''), ('ia_custo_mes', 'guardar', '', '', '', ''), ('pagamento_confirmado', 'guardar', '', '', '', ''),
  ('mensalidade_recebida', 'guardar', '', '', '', ''), ('taxa_recebida', 'guardar', '', '', '', ''), ('reativado', 'guardar', '', '', '', ''),
  ('reativado_apos_atraso', 'guardar', '', '', '', ''), ('cobranca_criada', 'guardar', '', '', '', ''), ('valor_atualizado', 'guardar', '', '', '', ''),
  -- a chave_asaas_recusada: a clínica com o link ligado recebe o e-mail com os passos e resolve no painel (rx_pagamento_asaas_chave, sql/293)
  ('asaas_producao', 'guardar', '', '', '', ''), ('chave_asaas_recusada', 'guardar', '', '', '', ''), ('pix_fora_asaas', 'guardar', '', '', '', ''),
  ('pix_cli904_nao_achada', 'guardar', '', '', '', ''), ('pix_cli904_cadastro_diferente', 'guardar', '', '', '', ''), ('pix_cli904_sql108', 'guardar', '', '', '', ''),
  ('cli904_sql113', 'guardar', '', '', '', ''), ('cli904_fica', 'guardar', '', '', '', ''),
  -- guardar: clientes
  ('whatsapp_voltou', 'guardar', '', '', '', ''), ('whatsapp_continua_fora', 'guardar', '', '', '', ''), ('whatsapp_religando', 'guardar', '', '', '', ''),
  ('whatsapp_outro_numero', 'guardar', '', '', '', ''), ('teste_volta_andou', 'guardar', '', '', '', ''), ('precisa_de_voce', 'guardar', '', '', '', ''),
  ('lembrete_nao_saiu', 'guardar', '', '', '', ''), ('integracao_agenda', 'guardar', '', '', '', ''), ('aviso_evento_nao_entregue', 'guardar', '', '', '', ''),
  ('franquia_80', 'guardar', '', '', '', ''), ('franquia_100', 'guardar', '', '', '', ''), ('teste_parado', 'guardar', '', '', '', ''),
  ('saiu_do_teste', 'guardar', '', '', '', ''), ('teste_encerrado_pelo_cliente', 'guardar', '', '', '', ''), ('contrato_parado', 'guardar', '', '', '', ''),
  ('contrato_sem_pagamento', 'guardar', '', '', '', ''), ('encerramento_adiado', 'guardar', '', '', '', ''), ('contrato_encerrado', 'guardar', '', '', '', ''),
  ('cancelamento_agendado', 'guardar', '', '', '', ''), ('cancelamento_desfeito', 'guardar', '', '', '', ''), ('exclusao_simulada', 'guardar', '', '', '', ''), ('congelamento', 'guardar', '', '', '', ''),
  ('troca_de_plano', 'guardar', '', '', '', ''), ('email_recebido', 'guardar', '', '', '', ''), ('email_avx', 'guardar', '', '', '', ''),
  ('dono_nao_confirmado', 'guardar', '', '', '', ''), ('link_conexao_nao_saiu', 'guardar', '', '', '', ''), ('desconectar_falhou', 'guardar', '', '', '', ''),
  -- guardar: gente nova e o que deu certo
  ('cadastro_teste', 'guardar', '', '', '', ''), ('contratacao_nova', 'guardar', '', '', '', ''), ('pedido_demonstracao', 'guardar', '', '', '', ''),
  ('mini_teste_comecou', 'guardar', '', '', '', ''), ('mini_teste_terminou', 'guardar', '', '', '', ''), ('pedido_chat', 'guardar', '', '', '', ''),
  ('onboarding_enviado', 'guardar', '', '', '', ''), ('onboarding_concluido', 'guardar', '', '', '', ''), ('no_ar', 'guardar', '', '', '', ''),
  ('teste_ambiente_criado', 'guardar', '', '', '', ''), ('teste_fim_proximo', 'guardar', '', '', '', ''), ('teste_encerrado', 'guardar', '', '', '', ''),
  ('painel_movimento', 'guardar', '', '', '', ''), ('central_entrada', 'guardar', '', '', '', ''), ('central_mudanca', 'guardar', '', '', '', ''),
  ('ia_voltou', 'guardar', '', '', '', ''),
  -- guardar: a lei
  ('exclusao_amanha', 'guardar', '', '', '', ''), ('exclusao_falhou', 'guardar', '', '', '', ''), ('dados_apagados', 'guardar', '', '', '', ''),
  ('limpeza_falhou', 'guardar', '', '', '', ''), ('contatos_chatwoot_ficaram', 'guardar', '', '', '', ''), ('contatos_antigos', 'guardar', '', '', '', ''),
  ('termos_nao_saiu', 'guardar', '', '', '', ''), ('conversas_enviadas', 'guardar', '', '', '', ''), ('conversas_falhou', 'guardar', '', '', '', ''),
  -- tecnico: para o Claude (Central › Avisos, Histórico, e as falhas abertas)
  ('falha_nova', 'tecnico', '', '', '', ''), ('falha_continua', 'tecnico', '', '', '', ''), ('falha_voltou', 'tecnico', '', '', '', ''),
  ('deploy_recusado', 'tecnico', '', '', '', ''), ('deploy_sem_prova', 'tecnico', '', '', '', ''), ('github_recusado', 'tecnico', '', '', '', ''),
  ('copia_n8n_parada', 'tecnico', '', '', '', ''), ('assinatura_recusada', 'tecnico', '', '', '', ''), ('caminho_inventado', 'tecnico', '', '', '', ''),
  ('assistente_dono_falhou', 'tecnico', '', '', '', ''), ('ia_falhou', 'tecnico', '', '', '', ''), ('retomada_falhou', 'tecnico', '', '', '', ''),
  ('central_erro', 'tecnico', '', '', '', ''), ('reenvio_sem_ip', 'tecnico', '', '', '', '')
$$;
COMMENT ON FUNCTION rx_aviso_tipos() IS 'A lista única dos tipos de aviso ao Jean e a rota de cada um: agora, emergencia, guardar ou tecnico (sql/298, DEC-520). Tipo novo entra aqui, num SQL novo; o verificar.mjs acusa o que faltar.';

-- O "calada_<motivo>" (rx_calada_avisar) que ainda não está na lista vale como "calada".
CREATE OR REPLACE FUNCTION rx_aviso_tipo_base(p_tipo text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN p_tipo LIKE 'calada\_%' AND NOT EXISTS (SELECT 1 FROM rx_aviso_tipos() t WHERE t.tipo = p_tipo) THEN 'calada' ELSE p_tipo END
$$;
COMMENT ON FUNCTION rx_aviso_tipo_base(text) IS 'O tipo como está na rx_aviso_tipos: o motivo novo da assistente calada vale como "calada" (sql/298, DEC-520).';

CREATE OR REPLACE FUNCTION rx_aviso_rota(p_tipo text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE((SELECT t.rota FROM rx_aviso_tipos() t WHERE t.tipo = rx_aviso_tipo_base(p_tipo)), 'guardar')
$$;
COMMENT ON FUNCTION rx_aviso_rota(text) IS 'Para onde vai o aviso: agora, emergencia, guardar ou tecnico; o tipo fora da rx_aviso_tipos é "guardar" (sql/298, DEC-520).';

CREATE OR REPLACE FUNCTION rx_aviso_pede_acao(p_tipo text) RETURNS boolean LANGUAGE sql IMMUTABLE AS $$
  SELECT rx_aviso_rota(p_tipo) IN ('agora', 'emergencia')
$$;
COMMENT ON FUNCTION rx_aviso_pede_acao(text) IS 'O aviso que fica não lido na Central: só o "agora" e a "emergencia" da rx_aviso_rota (sql/298, DEC-520; antes, a lista do sql/220). O resto nasce lido e vai para o Histórico.';

-- ============================================================ 2) a chave e a Maria
INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('aviso_negocio', 'NAO', 'O aviso que precisa do Jean vai à Maria como o evento aviso.negocio, e ela chama no WhatsApp (SIM); ou segue na Central, no aparelho e no e-mail (NAO). Só ligar depois de a Maria aceitar o tipo. Muda por SQL num PR (sql/298, DEC-520)', 2, true)
ON CONFLICT (chave) DO NOTHING;

CREATE OR REPLACE FUNCTION rx_maria_recebe() RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'maria_url' AND btrim(COALESCE(valor, '')) ~ '^https://')
     AND EXISTS (SELECT 1 FROM config_segredos WHERE nome = 'maria_eventos_chave' AND length(COALESCE(valor, '')) >= 32)
$$;
COMMENT ON FUNCTION rx_maria_recebe() IS 'Se o endereço e a chave da Maria estão na config_segredos (a regra da rx_maria_saida_lote; sql/298, DEC-520).';

CREATE OR REPLACE FUNCTION rx_aviso_pela_maria() RETURNS boolean LANGUAGE sql STABLE AS $$
  SELECT rx_central_cfg('aviso_negocio') = 'SIM' AND rx_maria_recebe()
$$;
COMMENT ON FUNCTION rx_aviso_pela_maria() IS 'Se o aviso "agora" vai pela Maria: a chave aviso_negocio ligada e a Maria configurada (sql/298, DEC-520).';

-- ============================================================ 3) o que saiu da Central para o Jean
CREATE TABLE IF NOT EXISTS aviso_saida (
  id         bigserial PRIMARY KEY,
  aviso_id   bigint,
  tipo       text NOT NULL,
  clinica    text NOT NULL DEFAULT '',
  chave      text NOT NULL,   -- rx_leitura: chave não é segredo
  canal      text NOT NULL,
  situacao   text NOT NULL DEFAULT 'esperando',
  evento_id  uuid,
  criado_em  timestamptz NOT NULL DEFAULT now(),
  proxima_em timestamptz NOT NULL DEFAULT now(),
  tentativas integer NOT NULL DEFAULT 0,
  fim_em     timestamptz,
  CONSTRAINT aviso_saida_canal_ck CHECK (canal IN ('maria', 'evento', 'email', 'hoje')),
  CONSTRAINT aviso_saida_situacao_ck CHECK (situacao IN ('esperando', 'avisado', 'fechado', 'mandar', 'mandado', 'desistiu'))
);
CREATE INDEX IF NOT EXISTS aviso_saida_chave_ix ON aviso_saida (chave, criado_em);
CREATE INDEX IF NOT EXISTS aviso_saida_aberta_ix ON aviso_saida (proxima_em) WHERE situacao IN ('esperando', 'mandar');
COMMENT ON TABLE aviso_saida IS 'O que saiu da Central para o Jean: pela Maria ou pelo e-mail de emergência (sql/298, DEC-520). Sem texto de ninguém; a linha sai em 90 dias.';
COMMENT ON COLUMN aviso_saida.id IS 'O número da linha.';
COMMENT ON COLUMN aviso_saida.aviso_id IS 'O aviso da Central (central_avisos); vazio no contato novo que não chegou à Maria.';
COMMENT ON COLUMN aviso_saida.tipo IS 'O tipo do aviso (rx_aviso_tipos), ou contato_sem_maria.';
COMMENT ON COLUMN aviso_saida.clinica IS 'O código da clínica, ou vazio.';
COMMENT ON COLUMN aviso_saida.chave IS 'O que não se repete em 24 horas: o aviso e a clínica; na emergência, o grupo.';
COMMENT ON COLUMN aviso_saida.canal IS 'maria (o evento aviso.negocio), evento (o evento próprio que ela já recebe), email ou hoje (o que o 02 avisa no aparelho e no e-mail, com a chave desligada).';
COMMENT ON COLUMN aviso_saida.situacao IS 'esperando a Maria confirmar, avisado (ela confirmou), fechado (lido ou resolvido antes), mandar (por e-mail), mandado ou desistiu (24 horas sem o e-mail sair).';
COMMENT ON COLUMN aviso_saida.evento_id IS 'O evento da maria_saida, no canal maria.';
COMMENT ON COLUMN aviso_saida.criado_em IS 'Quando o aviso nasceu; os 10 minutos e as 24 horas contam daqui.';
COMMENT ON COLUMN aviso_saida.proxima_em IS 'Quando o 01 tenta o e-mail (de novo a cada 10 minutos).';
COMMENT ON COLUMN aviso_saida.tentativas IS 'Quantas vezes o 01 pegou a linha para mandar.';
COMMENT ON COLUMN aviso_saida.fim_em IS 'Quando terminou.';

-- O que faz de dois avisos o mesmo, nas 24 horas: o tipo (a causa, e não o nome do aviso, que junta várias) e a clínica. A urgência que
-- não chegou soma a conversa: cada paciente chega uma vez; sem o número dela, vai sempre. Dois pagamentos sem dono são dois avisos: sem a
-- clínica, o que separa um do outro é o texto. A falha é a mesma pelo workflow e pelo tipo do erro: o número dela muda quando ela reabre.
CREATE OR REPLACE FUNCTION rx_aviso_chave(p_tipo text, p_cliente text, p_texto text, p_falha bigint) RETURNS text LANGUAGE sql VOLATILE AS $$
  SELECT COALESCE(p_tipo, '') || ':' || COALESCE(p_cliente, '')
    || CASE p_tipo WHEN 'pagamento_nao_identificado' THEN ':' || md5(COALESCE(p_texto, ''))
                   WHEN 'urgencia_nao_chegou' THEN ':conversa ' || COALESCE(substring(p_texto FROM 'Conversa: ([A-Za-z0-9_-]*[A-Za-z0-9][A-Za-z0-9_-]*)'), 'sem número ' || gen_random_uuid()) ELSE '' END
    || COALESCE((SELECT ':falha ' || md5(f.workflow || '|' || f.tipo) FROM central_falhas_estado f WHERE f.id = p_falha), '')
$$;
COMMENT ON FUNCTION rx_aviso_chave(text, text, text, bigint) IS 'A chave do aviso "agora" que não se repete em 24 horas: o tipo, a clínica e, na urgência, a conversa; na falha, o workflow e o tipo do erro (sql/298, DEC-520).';

CREATE OR REPLACE FUNCTION rx_aviso_sair() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE t record; c cadastro; v_canal text; v_chave text; v_evento uuid; v_clinica text := ''; v_nome text := '';
BEGIN
  SELECT * INTO t FROM rx_aviso_tipos() x WHERE x.tipo = rx_aviso_tipo_base(NEW.tipo);
  IF NOT FOUND OR t.rota NOT IN ('agora', 'emergencia') OR t.aviso = '-' THEN RETURN NULL; END IF;
  SELECT * INTO c FROM cadastro k WHERE NEW.cliente_id <> '' AND k.cliente_id = NEW.cliente_id LIMIT 1;
  IF FOUND THEN
    -- A clínica de teste nossa fica só na Central.
    IF upper(btrim(COALESCE(c.interna, ''))) = 'SIM' THEN RETURN NULL; END IF;
    v_clinica := c.cliente_id; v_nome := left(rx_central_nome(c), 120);
  END IF;
  IF t.rota = 'emergencia' THEN
    v_canal := 'email';
    v_chave := 'emergencia:' || t.aviso || CASE WHEN t.aviso = 'cada' THEN ':' || NEW.tipo || ':' || NEW.id ELSE '' END;
  ELSE
    IF rx_aviso_pela_maria() THEN
      v_canal := CASE WHEN t.evento <> '' THEN 'evento' WHEN t.aviso <> '' THEN 'maria' ELSE 'email' END;
    ELSIF COALESCE(current_setting('rx.aviso_do_02', true), '') = '1' THEN
      RETURN NULL;   -- desligada: o 02 cuida do aparelho e do e-mail, como sempre
    ELSE
      v_canal := 'email';   -- o SQL que grava direto não passa pelo 02: sem isto, ele não tocava em lugar nenhum
    END IF;
    v_chave := rx_aviso_chave(NEW.tipo, NEW.cliente_id, NEW.texto, NEW.falha_id);
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext('aviso_saida:' || v_chave));
  -- O que se resolveu antes de sair não conta: a segunda queda do WhatsApp no dia é outra queda. No evento próprio, quem não repete
  -- é a Maria: aqui só se confere se ele chegou.
  IF EXISTS (SELECT 1 FROM aviso_saida s WHERE s.chave = v_chave AND s.criado_em > now() - interval '24 hours'
                AND s.situacao <> 'fechado' AND NOT (v_canal = 'evento' AND s.situacao = 'avisado')
                AND NOT (s.canal = 'hoje' AND s.situacao <> 'mandado')) THEN RETURN NULL; END IF;
  -- A mesma queda da Maria já foi contada pelo contato que não chegou a ela.
  IF NEW.tipo = 'aviso_maria' AND EXISTS (SELECT 1 FROM aviso_saida s WHERE s.tipo = 'contato_sem_maria' AND s.criado_em > now() - interval '24 hours') THEN RETURN NULL; END IF;
  IF v_canal = 'maria' THEN
    v_evento := gen_random_uuid();
    -- O contrato: o envelope de sempre, com o aviso nos dados. O ref_externa é o código da clínica ou, sem ela, o aviso.
    INSERT INTO maria_saida (evento_id, tipo, ref_externa, ocorrencia, corpo) VALUES (v_evento, 'aviso.negocio', COALESCE(NULLIF(v_clinica, ''), t.aviso), NEW.id::text,
      jsonb_build_object('versao', 1, 'evento_id', v_evento, 'tipo', 'aviso.negocio',
        'ocorrido_em', to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD"T"HH24:MI:SS') || '-03:00',
        'ref_externa', COALESCE(NULLIF(v_clinica, ''), t.aviso),
        'dados', jsonb_build_object('aviso', t.aviso, 'clinica', v_clinica, 'clinica_nome', v_nome,
          -- a conversa da urgência vai junto, porque a Maria também separa os avisos pelo que decidir (só o número)
          'decidir', t.decidir || COALESCE(' Conversa ' || substring(v_chave FROM ':conversa ([A-Za-z0-9_-]+)$') || '.', ''))));
  END IF;
  INSERT INTO aviso_saida (aviso_id, tipo, clinica, chave, canal, situacao, evento_id)
  VALUES (NEW.id, NEW.tipo, v_clinica, v_chave, v_canal, CASE WHEN v_canal = 'email' THEN 'mandar' ELSE 'esperando' END, v_evento);
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN
  -- O aviso continua na Central, não lido; a saída nunca derruba quem grava.
  RAISE WARNING 'rx_aviso_sair(%): %', NEW.tipo, SQLSTATE;
  RETURN NULL;
END $$;
COMMENT ON FUNCTION rx_aviso_sair() IS 'Depois de gravar cada aviso da Central (sql/298, DEC-520): o "agora" vai à Maria (com a chave aviso_negocio) e a "emergencia" à fila do e-mail do 01, uma vez em 24 horas.';
DROP TRIGGER IF EXISTS central_avisos_sair ON central_avisos;
CREATE TRIGGER central_avisos_sair AFTER INSERT ON central_avisos FOR EACH ROW EXECUTE FUNCTION rx_aviso_sair();

-- ============================================================ 4) o que o 02 chama
-- Grava e diz o que o 02 faz: aparelho (o sinal) e email (o e-mail de hoje). O "Precisa de você" é da clínica: toca o aparelho
-- dela e não entra na Central do Jean.
CREATE OR REPLACE FUNCTION rx_aviso_do_02(p_categoria text, p_tipo text, p_cliente text, p_texto text, p_falha text)
RETURNS TABLE (id bigint, rota text, aparelho boolean, email boolean) LANGUAGE plpgsql AS $$
DECLARE v_hoje boolean; v_falha bigint; v_chave text;
BEGIN
  IF p_categoria = 'painel_chamado' THEN RETURN QUERY SELECT NULL::bigint, 'guardar'::text, true, false; RETURN; END IF;
  PERFORM set_config('rx.aviso_do_02', '1', true);
  id := rx_central_aviso_gravar(p_categoria, p_tipo, p_cliente, p_texto, p_falha);
  PERFORM set_config('rx.aviso_do_02', '', true);
  rota := rx_aviso_rota(p_tipo);
  v_hoje := rota = 'agora' AND NOT rx_aviso_pela_maria();
  -- O mesmo aviso chama uma vez só em 24 horas, também a falha que fecha e reabre (a rx_aviso_chave). O WhatsApp que caiu e a saída confirmada
  -- ficam fora: cada queda é outra, e eles seguem como sempre. Conta o que saiu (o e-mail confirmado ou, sem e-mail, o sinal no aparelho) ou o que está saindo agora: se o
  -- primeiro envio não saiu, a próxima chama de novo. O aviso continua não lido na Central.
  IF v_hoje AND (SELECT t.evento = '' FROM rx_aviso_tipos() t WHERE t.tipo = rx_aviso_tipo_base(p_tipo)) THEN
    SELECT a.falha_id INTO v_falha FROM central_avisos a WHERE a.id = rx_aviso_do_02.id;
    v_chave := rx_aviso_chave(p_tipo, COALESCE(p_cliente, ''), p_texto, v_falha);
    PERFORM pg_advisory_xact_lock(hashtext('aviso_saida:' || v_chave));
    IF EXISTS (SELECT 1 FROM aviso_saida s WHERE s.chave = v_chave AND s.criado_em > now() - interval '24 hours'
                  AND (s.situacao IN ('mandado', 'avisado') OR s.canal = 'hoje' AND s.situacao = 'esperando' AND s.criado_em > now() - interval '2 minutes')) THEN
      v_hoje := false;
    ELSE
      INSERT INTO aviso_saida (aviso_id, tipo, clinica, chave, canal, situacao) VALUES (rx_aviso_do_02.id, p_tipo, COALESCE(p_cliente, ''), v_chave, 'hoje', 'esperando');
    END IF;
  END IF;
  aparelho := v_hoje OR p_tipo IN ('aviso_teste', 'pedido_chat_equipe');
  email := v_hoje AND p_categoria IN ('alertas', 'falhas');
  RETURN NEXT;
END $$;
COMMENT ON FUNCTION rx_aviso_do_02(text, text, text, text, text) IS 'O workflow 02: grava o aviso (rx_central_aviso_gravar) e diz se toca o aparelho e se manda o e-mail, pela rx_aviso_rota (sql/298, DEC-520).';

CREATE OR REPLACE FUNCTION rx_aviso_do_02_saiu(p_aviso bigint, p_saiu boolean) RETURNS int LANGUAGE sql AS $$
  WITH u AS (UPDATE aviso_saida SET situacao = 'mandado', fim_em = now() WHERE p_saiu AND aviso_id = p_aviso AND canal = 'hoje' AND situacao = 'esperando' RETURNING 1) SELECT count(*)::int FROM u
$$;
COMMENT ON FUNCTION rx_aviso_do_02_saiu(bigint, boolean) IS 'O 02, depois do Resend: com o id do envio (ou, no aviso sem e-mail, o sinal aceito por um aparelho), o aviso conta como dado por 24 horas (sql/298, DEC-520).';

-- ============================================================ 5) o e-mail de emergência (o 01, a cada 2 minutos)
CREATE OR REPLACE FUNCTION rx_emergencia_lote() RETURNS TABLE (ids bigint[], lote text, assunto text, html text) LANGUAGE plpgsql AS $$
DECLARE s record; m maria_saida; v_linhas text; v_n int; v_um text;
BEGIN
  DELETE FROM aviso_saida a WHERE a.criado_em < now() - interval '90 days';
  -- a) o que espera a Maria: ela confirmou; ou recusou, ou passaram 10 minutos.
  FOR s IN SELECT * FROM aviso_saida a WHERE a.situacao = 'esperando' AND a.canal <> 'hoje' FOR UPDATE SKIP LOCKED LOOP
    m := NULL;
    IF s.canal = 'maria' THEN SELECT * INTO m FROM maria_saida q WHERE q.evento_id = s.evento_id FOR UPDATE;
    ELSE
      SELECT q.* INTO m FROM maria_saida q WHERE q.ref_externa = s.clinica AND q.criado_em > s.criado_em - interval '1 hour'
         AND q.tipo = (SELECT t.evento FROM rx_aviso_tipos() t WHERE t.tipo = s.tipo) ORDER BY q.criado_em DESC LIMIT 1;
    END IF;
    IF m.estado = 'entregue' THEN
      UPDATE aviso_saida a SET situacao = 'avisado', fim_em = now() WHERE a.id = s.id;
    ELSIF COALESCE(m.estado, '') NOT IN ('erro', 'desistiu') AND s.criado_em > now() - interval '10 minutes' THEN
      CONTINUE;
    ELSIF NOT EXISTS (SELECT 1 FROM central_avisos v WHERE v.tipo = s.tipo AND v.lido_em IS NULL AND v.recebido_em >= s.criado_em - interval '1 minute'
                         AND (s.clinica = '' OR v.cliente_id = s.clinica)) THEN
      -- Lido pelo Jean, ou o par fechou (o WhatsApp voltou): não há mais o que avisar.
      UPDATE aviso_saida a SET situacao = 'fechado', fim_em = now() WHERE a.id = s.id;
    ELSIF s.canal = 'maria' AND m.estado = 'pendente' AND m.enviando_em > now() - interval '5 minutes' THEN
      CONTINUE;   -- está saindo agora: a resposta dela decide
    ELSE
      UPDATE aviso_saida a SET situacao = 'mandar' WHERE a.id = s.id;
    END IF;
    -- Resolvido por aqui, o evento parado na fila não chega horas depois.
    IF s.canal = 'maria' THEN
      UPDATE maria_saida q SET estado = 'venceu', corpo = NULL, fim_em = now() WHERE q.evento_id = s.evento_id AND q.estado = 'pendente';
    END IF;
  END LOOP;
  -- b) o contato novo que não chegou à Maria em 10 minutos (DEC-261: lead novo nunca fica sem resposta). Um por pessoa.
  IF rx_maria_recebe() THEN
    INSERT INTO aviso_saida (tipo, chave, canal, situacao)
    SELECT DISTINCT 'contato_sem_maria', 'contato:' || q.ref_externa, 'email', 'mandar' FROM maria_saida q
     WHERE q.tipo IN ('ficha.iniciada', 'ficha.concluida', 'formulario.enviado', 'mini_teste.concluido') AND q.estado IN ('pendente', 'erro', 'desistiu')
       AND q.criado_em BETWEEN now() - interval '2 days' AND now() - interval '10 minutes'
       AND NOT EXISTS (SELECT 1 FROM aviso_saida a WHERE a.chave = 'contato:' || q.ref_externa);
  END IF;
  -- c) um e-mail só com tudo o que está para sair.
  UPDATE aviso_saida a SET situacao = 'desistiu', fim_em = now() WHERE a.situacao = 'mandar' AND a.tentativas > 0 AND a.criado_em < now() - interval '24 hours';
  WITH pega AS (
    UPDATE aviso_saida a SET tentativas = a.tentativas + 1, proxima_em = now() + interval '10 minutes'
     WHERE a.id IN (SELECT x.id FROM aviso_saida x WHERE x.situacao = 'mandar' AND x.proxima_em <= now() ORDER BY x.id LIMIT 50 FOR UPDATE SKIP LOCKED)
    RETURNING a.*),
  linhas AS (
    SELECT p.id, COALESCE(t.titulo, 'Um contato novo não chegou à Maria') AS titulo,
           COALESCE(t.decidir || COALESCE(' Conversa ' || substring(p.chave FROM ':conversa ([A-Za-z0-9_-]+)$') || '.', ''), 'Fale você com a pessoa: o nome e o WhatsApp estão na Central, em Leads.') AS decidir,
           (SELECT rx_central_nome(k) FROM cadastro k WHERE p.clinica <> '' AND k.cliente_id = p.clinica LIMIT 1) AS nome, p.clinica
      FROM pega p LEFT JOIN rx_aviso_tipos() t ON t.tipo = rx_aviso_tipo_base(p.tipo)),
  juntas AS (
    SELECT min(l.id) AS ordem, count(*) AS vezes, l.titulo, l.decidir, l.nome, l.clinica FROM linhas l GROUP BY l.titulo, l.decidir, l.nome, l.clinica)
  SELECT (SELECT array_agg(l.id ORDER BY l.id) FROM linhas l), count(*)::int, min(j.titulo),
         string_agg('<p style="margin:0 0 16px"><strong>' || rx_html(j.titulo) || CASE WHEN j.vezes > 1 THEN ' (' || j.vezes || ')' ELSE '' END || '</strong>'
           || CASE WHEN j.nome IS NOT NULL THEN '<br>' || rx_html(j.nome) || ' (' || rx_html(j.clinica) || ')' ELSE '' END
           || '<br>' || rx_html(j.decidir) || '</p>', '' ORDER BY j.ordem)
    INTO ids, v_n, v_um, v_linhas FROM juntas j;
  IF ids IS NULL THEN RETURN; END IF;
  assunto := CASE WHEN v_n = 1 THEN v_um ELSE 'RXSync: ' || v_n || ' avisos' END;
  html := rx_email_moldura(v_linhas || '<p style="margin:0 0 16px">Este e-mail só leva o que não pôde ir pelo WhatsApp.</p>'
    || '<p style="margin:0"><a href="https://rxsync.com.br/central/#avisos" style="color:#0A5148">Abrir os avisos na Central</a></p>');
  lote := md5(array_to_string(ids, ',') || html);
  RETURN NEXT;
END $$;
COMMENT ON FUNCTION rx_emergencia_lote() IS 'O e-mail de emergência que o workflow 01 manda (sql/298, DEC-520): a emergência, o que a Maria não confirmou em 10 minutos e o contato novo que não chegou a ela, num e-mail só. Sem nada a mandar, nenhuma linha.';

CREATE OR REPLACE FUNCTION rx_emergencia_mandado(p_ids bigint[], p_saiu boolean) RETURNS int LANGUAGE sql AS $$
  WITH u AS (UPDATE aviso_saida SET situacao = 'mandado', fim_em = now() WHERE p_saiu AND id = ANY (p_ids) AND situacao = 'mandar' RETURNING 1) SELECT count(*)::int FROM u
$$;
COMMENT ON FUNCTION rx_emergencia_mandado(bigint[], boolean) IS 'O 01, depois do Resend: com o id do envio, a linha fecha; sem ele, tenta de novo em 10 minutos, por 24 horas (sql/298, DEC-520).';

-- ============================================================ 6) o par da falha que deixou cliente para trás
DO $$
DECLARE v text := pg_get_functiondef('rx_central_aviso_chegou()'::regprocedure); a text := $a$tipo IN ('falha_nova', 'falha_continua')$a$; b text := $b$tipo IN ('falha_nova', 'falha_continua', 'falha_cliente', 'falha_cobranca', 'email_cobranca_asaas')$b$;
BEGIN
  IF position(b IN v) > 0 THEN RETURN; END IF;
  IF position(a IN v) = 0 THEN RAISE EXCEPTION 'sql/298: não achei o par da falha na rx_central_aviso_chegou'; END IF;
  EXECUTE replace(v, a, b);
END $$;

ALTER TABLE saida_avisos DROP CONSTRAINT IF EXISTS saida_avisos_por_check;
ALTER TABLE saida_avisos ADD CONSTRAINT saida_avisos_por_check CHECK (por IN ('maria', 'central', 'email', 'antes'));
COMMENT ON COLUMN saida_avisos.por IS 'maria: ela avisa o Jean; central: ela recebeu o evento e não avisa (o aviso fica guardado, e o passo é dela); email: ela recusou ou não recebeu (o passo é do Jean); antes: já tinha saído no sql/287.';
-- O "Saiu do teste" (sql/287) é só guardado, e não diz mais que a Maria não vai perguntar o motivo: daqui não dá para saber.
DO $$
DECLARE v text := pg_get_functiondef('rx_saida_avisos()'::regprocedure);
  a text := 'A Maria não vai perguntar o motivo. Se quiser saber, fale você com a pessoa.'; b text := 'Se quiser saber o motivo, veja antes no cartão se a Maria já falou com a pessoa.';
  c text := $c$v_por := CASE WHEN m.jean_avisado THEN 'maria' ELSE 'email' END;$c$;
  d text := $d$v_por := CASE WHEN m.jean_avisado THEN 'maria' WHEN m.estado = 'entregue' THEN 'central' ELSE 'email' END;$d$;
BEGIN
  IF position(b IN v) > 0 AND position(d IN v) > 0 THEN RETURN; END IF;
  IF position(a IN v) = 0 OR position(c IN v) = 0 THEN RAISE EXCEPTION 'sql/298: não achei os dois trechos na rx_saida_avisos'; END IF;
  EXECUTE replace(replace(v, a, b), c, d);
END $$;
-- A Maria que recebeu o evento continua com o passo (perguntar o motivo), mesmo sem dizer que avisa o Jean: o aviso daqui é só guardado.
COMMENT ON FUNCTION rx_saida_sem_maria(crm_leads) IS 'Se a Maria recusou ou não recebeu o evento desta conta apagada (saida_avisos.por = email): ela não pergunta, e o passo é do Jean. A que recebeu fica com o passo (sql/287, DEC-504; sql/298, DEC-520).';
COMMENT ON FUNCTION rx_saida_avisos() IS 'O 44, a cada minuto: quem acabou de sair do teste e de que a Maria não disse que avisa o Jean, para o aviso ficar guardado na Central, sem e-mail nem toque; uma vez por saída (sql/287, DEC-504; sql/298, DEC-520).';

-- ============================================================ 7) os e-mails de lead
CREATE OR REPLACE FUNCTION rx_lead_email_cota(p_tipo text) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('mandar', COALESCE(p_tipo, '') = 'chat' OR NOT rx_maria_recebe())
$$;
COMMENT ON FUNCTION rx_lead_email_cota(text) IS 'Se o lead novo vai ao Jean por e-mail (20, 40, 41 e 45): o chat, que só pergunta com a Maria fora, sempre; o cadastro, o pedido e o teste, só sem a Maria configurada (sql/298, DEC-520). Com ela, o que não chegar em 10 minutos vai pela rx_emergencia_lote.';
DELETE FROM central_config WHERE chave = 'leads_email_teto';
DELETE FROM estado_workflows WHERE workflow = 'leads' AND chave = 'email_dia';

-- ============================================================ 8) o que já está guardado (nada é apagado)
UPDATE central_avisos SET lido_em = now() WHERE lido_em IS NULL AND NOT rx_aviso_pede_acao(tipo);

SELECT rx_leitura_liberar();
