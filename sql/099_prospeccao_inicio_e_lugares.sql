-- sql/099: a tela inicial da Prospecção com o "Retomar" e os lugares novos do assistente da Central (DEC-211, etapa E5 da
-- prospecção mais simples).
-- O que é:
--   1) rx_prosp_resumo_inicio (o "resultados" da prosp_inicio): sai o "para_aprovar" (o aprovar saiu no sql/095) e entram
--      o último envio de verdade (ultimo_envio_em), os contatos que ainda não viraram lead (contatos) e os que saem em até 7
--      dias (contatos_vencendo_7d), para a tela mostrar "Parada desde…" e o "Retomar";
--   2) a rx_central_ia_prompt copiada sem mudança de regra, para o scripts/ia_listas.mjs --gravar escrever nela os lugares
--      novos da Central (a Prospecção sem abas, com Leads, Números, Prompt da IA, Públicos e Relatório). Antes, os lugares
--      ficavam no sql/094, que já foi aplicado e não pode ser editado.
-- Quem usa: workflow 04 (prosp_inicio) e o assistente da Central (workflow 06, pela rx_central_ia_prompt).
-- Pode rodar de novo: sim (CREATE OR REPLACE).
-- Funções copiadas (só os trechos marcados "sql/099" e os lugares gerados mudam; um SQL futuro parte desta versão):
--   rx_prosp_resumo_inicio (do sql/035) e rx_central_ia_prompt (do sql/094).
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

CREATE OR REPLACE FUNCTION rx_prosp_resumo_inicio() RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'ultimos_7_dias', rx_prosp_relatorio(jsonb_build_object('de', (rx_prosp_hoje() - 6)::text, 'nivel', 'campanha'))->'linhas',
    -- sql/099 (DEC-211): para o "Retomar" da tela inicial: o último envio de verdade, os contatos que ainda não viraram lead
    -- e os que saem em até 7 dias (o "para_aprovar" saiu no sql/095).
    'ultimo_envio_em', (SELECT max(criada_em) FROM prosp_mensagens WHERE direcao = 'saiu' AND situacao = 'enviada' AND autor IN ('disparo', 'followup')),
    'contatos', (SELECT count(*) FROM prosp_contatos c WHERE NOT EXISTS (SELECT 1 FROM prosp_leads l WHERE l.telefone = c.telefone)),
    'contatos_vencendo_7d', (SELECT count(*) FROM prosp_contatos c WHERE c.apagar_em <= rx_prosp_hoje() + 7 AND NOT EXISTS (SELECT 1 FROM prosp_leads l WHERE l.telefone = c.telefone)),
    'com_voce', (SELECT count(*) FROM prosp_leads WHERE situacao = 'com_voce'),
    'na_fila', (SELECT count(*) FROM prosp_leads WHERE situacao = 'na_fila'),
    'avisos_na_fila', (SELECT count(*) FROM prosp_avisos WHERE enviado_em IS NULL AND tentativas < 5),
    'disparo_liberado', rx_prosp_disparo_liberado(),
    'custos', (SELECT COALESCE(jsonb_object_agg(tipo, jsonb_build_object('valor', valor, 'descricao', descricao, 'atualizado_em', atualizado_em)), '{}') FROM prosp_custos),
    'motor', rx_prosp_motor());   -- sql/035
$$;

CREATE OR REPLACE FUNCTION rx_central_ia_prompt() RETURNS text LANGUAGE sql STABLE AS $$
  SELECT 'Você é o assistente da Central RXSync, a ferramenta interna em que o Jean (dono da RXSync) administra as clínicas clientes. '
    || 'Hoje é ' || to_char(rx_central_hoje(), 'DD/MM/YYYY') || ' (horário de Brasília).' || E'\n\n'
    || 'Regras fixas:' || E'\n'
    || '- Responda em português do Brasil, curto e direto, em tópicos quando ajudar.' || E'\n'
    || '- Use só o que as ferramentas devolverem e diga de que tela veio cada número. Se não souber, diga que não sabe.' || E'\n'
    || '- Para mudar qualquer coisa, use a ferramenta "propor". Nada muda sem o Jean tocar em Confirmar na tela; nunca diga que já mudou.' || E'\n'
    || '- Nunca peça, mostre nem tente descobrir CPF, CNPJ, senhas, chaves, tokens, dados de pacientes, o texto das conversas da prospecção ou do teste ao vivo do site. '
    || 'Os e-mails e números aparecem mascarados de propósito: não tente adivinhar o valor completo.' || E'\n'
    || '- Segurança (senha, sair, aparelhos, acessos), números de WhatsApp da prospecção, chaves da API e exportar ficam fora: diga ao Jean para usar a tela.' || E'\n'
    || '- Você não dá orientação clínica, diagnóstico nem prescrição.' || E'\n'
    || '- Formato: texto simples para ler no celular. Negrito só com um asterisco de cada lado (*assim*), nunca dois; listas com "• "; sem títulos com # e sem tabelas.' || E'\n'
    -- lugares-ia: começo (gerado pelo scripts/ia_listas.mjs --gravar; não edite à mão)
    || '- Lugares da Central: quando indicar onde fazer algo na Central, use só um destes caminhos, escritos assim: Agregados de pacientes; Ajustes da Central; API (Enterprise); Avisos; Clientes; Crescimento; Demonstrações; Demonstrações › Novo link; Financeiro; Métricas; Prospecção; Prospecção › Conversas; Prospecção › Leads; Prospecção › Mais › Buscas; Prospecção › Mais › Custos; Prospecção › Mais › Regras; Prospecção › Mais › Relatórios; Prospecção › Novo anúncio; Prospecção › Novo conjunto; Prospecção › Números; Prospecção › Públicos; Saúde do sistema; Segurança; Segurança › Registro; Uso e limites. Nunca invente outro caminho; se não souber o lugar, diga para procurar pelo nome na busca da Central.' || E'\n'
    || '- Lugares do painel da clínica (o que a clínica vê em /painel/): quando disser onde a clínica muda algo, use só um destes caminhos (entre parênteses, o que fica em cada lugar): Agenda; Agenda › Ajustes da agenda; Agenda › Ajustes da agenda › Feriados (Bloquear feriados); Agenda › Ajustes da agenda › Horários de atendimento; Agenda › Ajustes da agenda › Integração e planilhas; Agenda › Ajustes da agenda › Integração e planilhas › Importações da agenda; Agenda › Ajustes da agenda › Integração e planilhas › Importar a agenda de outro sistema; Agenda › Ajustes da agenda › Integração e planilhas › Link de agendamento do seu sistema (Enviar link de agendamento, Link de agendamento); Agenda › Ajustes da agenda › Integração e planilhas › Reservio (Integração com o Reservio); Agenda › Ajustes da agenda › Médicos e tipos (Agenda por médico); Agenda › Ajustes da agenda › Perguntas antes de agendar (Perguntas antes de agendar); Agenda › Ajustes da agenda › Receber dos pacientes (Mandar o link de pagamento depois de marcar, Link de pagamento da clínica, Frase que vai junto, Valor da consulta, para o Asaas, Mandar também no lembrete); Agenda › Ajustes da agenda › Regras da agenda (Duração da consulta, Intervalo entre consultas, Antecedência mínima, Marcar com até quantos dias, Fuso horário, Agrupar pacientes); Agenda › Documentos; Agenda › Lista de espera; Agenda › Mais › Bloquear horário; Agenda › Nova consulta; Assistente; Assistente › Informações extras (Informações extras); Assistente › Jeito de conversar (Primeira mensagem, Tom de voz, Horário de funcionamento, Horário da equipe, Fora do horário da equipe, Política de privacidade da clínica); Assistente › Limites (Assuntos que ela evita, Palavras proibidas, Números que ela não responde, Regras de linguagem); Assistente › Mensagens automáticas (Lembretes de consulta, Retomar conversa parada, Pesquisa de satisfação, Quando perguntar, Link de avaliação no Google, Avisar retorno vencido, Prazo de retorno padrão, Convidar quem sumiu, Convidar depois de, Limite de avisos por dia); Assistente › O que ela faz (Leitura de fotos e PDFs, Agendamento pela assistente, Resumo do paciente, Fila de espera, Reconhecer quem volta, 1ª vez ou retorno no resumo); Assistente › Perguntas frequentes; Assistente › Sua clínica (Nome da clínica, Apresentação, Serviços e consultas, O que vocês não fazem, Profissionais, Endereço, Como chegar); Assistente › Urgência e equipe (O que é urgência, Resposta de urgência, Telefone de urgência, Quando chamar alguém da equipe, WhatsApp que recebe os avisos, Pausa quando a equipe responde); Assistente › Valores, convênios e regras (Preços, Formas de pagamento, Convênios, Regras de agendamento); Conta; Conta › Acessos recentes; Conta › Assistente de gestão (Assistente de gestão, Números autorizados, Pode fazer alterações, Resumo da agenda no WhatsApp, Dias do resumo); Conta › Baixar meus dados; Conta › Contato e responsável técnico (E-mail da conta, Telefone do responsável, Telefone da recepção, Responsável técnico, Registro no conselho, Quem atende no WhatsApp, Sistema de gestão que vocês usam); Conta › Dados do contrato; Conta › Equipe; Conta › O que mudou no painel; Conta › Plano e pagamento; Conta › WhatsApp da clínica; Hoje; Hoje › Ver resultados; Pacientes; Pacientes › Mais › Organizar: duplicados e importação; Pacientes › Mais › Organizar: duplicados e importação › Importações; Pacientes › Mais › Organizar: duplicados e importação › Importar pacientes; Pacientes › Mais › Organizar: duplicados e importação › Possíveis duplicados; Pacientes › Novo paciente. Nunca invente outro caminho; se o assunto não estiver nesta lista, diga para a clínica procurar pelo nome na lupa do painel.'
    -- lugares-ia: fim
    ;
$$;

