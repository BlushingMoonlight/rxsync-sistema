# Pacotes do SaaS (para o pente fino)

O SaaS da RXSync dividido em **19 pacotes**, de ponta a ponta, para o pente fino ser feito um pacote por vez. Esta página
é só o mapa: não aponta problema, não propõe mudança. O detalhe de cada parte continua na página do mapa que já a
descreve (o link em cada pacote).

## Regras deste trabalho (valem também para o pente fino)

1. **O objetivo é que o que JÁ EXISTE funcione sem bug.** Nada novo: nenhum recurso, nenhuma tela, nenhum serviço.
2. **Não trocar o que funciona por algo "melhor" ou "mais moderno".** Não refatorar, não reorganizar, não renomear, não
   mudar a estrutura.
3. **Bug** = algo que não faz o que o próprio sistema promete (na tela, no texto, nos Termos, no mapa ou numa decisão
   registrada), que quebra, perde dado, cobra errado, manda mensagem errada ou expõe dado. Gosto pessoal, estilo de
   código e "poderia ser assim" **não** são bug.
4. **Nenhuma Issue nova.** Nada de lista de "melhorias" ou de "ideias".

**Como ler:** cada peça (workflow, tabela, página do site, tela do painel e da Central) tem **um dono só**. Quando outro
pacote usa a peça, ele aparece em "Fronteiras" como "usa". Os workflows vão pelo número; as funções do banco, pelo
prefixo ou pelo nome das principais (a lista inteira está no [banco](banco.md), seção 9).

**Fora do escopo:** o projeto do Dr. André (DEC-153): o workflow 42, as 5 tabelas `demo_*` e a pasta
`demo/drandrepontes/` do site.

## Resumo

Peso = o que acontece se quebrar.

| # | Pacote | O que faz (uma frase) | Quem usa | Peso |
| --- | --- | --- | --- | --- |
| P01 | Site e contratação | A página inicial, a página do anúncio, o teste ao vivo, os guias e o contratar, até o cadastro nascer. | visitante | dinheiro (contratação que não chega) |
| P02 | Onboarding e conexão do WhatsApp | Do e-mail de onboarding à assistente no ar no WhatsApp da clínica. | clínica | atendimento parado |
| P03 | Atendimento ao paciente pela IA | A mensagem do paciente no WhatsApp até a resposta da assistente, com urgência, documentos e "Precisa de você". | paciente, clínica | atendimento parado e dado de paciente |
| P04 | Agenda e consultas | Horários, médicos, tipos, feriados, regras e as consultas marcadas, remarcadas e canceladas. | clínica, paciente | atendimento parado e dado de paciente |
| P05 | Integração de agenda (Reservio e link) | A agenda da RXSync ligada ao Reservio ou ao link de agendamento de outro sistema. | clínica | atendimento (consulta perdida ou dupla) |
| P06 | Pacientes | A lista e a ficha dos pacientes, juntar duplicados e importar planilha. | clínica | dado de paciente |
| P07 | Lembretes e mensagens automáticas | Lembretes, fila de espera, retomada, pesquisa, retorno e convites. | paciente, clínica | mensagem errada ao paciente |
| P08 | Pagamento das consultas | O Asaas da própria clínica: link de pagamento por consulta e a baixa automática. | clínica, paciente | dinheiro (da clínica) |
| P09 | Painel da clínica (entrada, conta, equipe) | Entrar no painel, Hoje, Resultados, Conta e Equipe, e o backend de todas as telas do painel. | clínica (dono e equipe) | dado (acesso indevido) e só incômodo |
| P10 | Assistente de gestão | O assistente do dono no WhatsApp e no painel, que consulta e, com permissão, muda a agenda. | clínica (dono) | dado de paciente e agenda errada |
| P11 | Cobrança e assinatura da RXSync | Cobrar as clínicas no Asaas da RXSync: assinatura, taxa, atraso, suspensão e cancelamento. | clínica, Jean | dinheiro |
| P12 | Teste grátis e fim de contrato | Os 7 dias de teste, a jornada do teste, o fim do teste ou do contrato e o envio das conversas. | clínica | dinheiro e perda de dado |
| P13 | Central RXSync | O painel do Jean: entrada, Hoje, Clientes, Financeiro, Avisos, Análise, Segurança, Ajustes e a IA da Central. | Jean | dinheiro e dado (edita clientes) |
| P14 | Prospecção | Busca no Google Maps, disparo, respostas com IA e medição, com os números `prospec-`. | Jean, contatos de fora | mensagem errada a terceiros e bloqueio do número |
| P15 | Demonstrações | A demonstração por link com a marca da clínica, e o que o médico viu. | Jean, médico convidado | só incômodo (e dado do uso) |
| P16 | API Enterprise | A API para o sistema da clínica, os avisos de eventos assinados e o envio de mensagens pedido pela API. | sistema da clínica Enterprise | dado de paciente |
| P17 | Sistema: publicação, avisos internos e falhas | Publicar SQL e workflows, cópia do n8n, avisos internos, alertas de falha, segredos e os verificadores. | Jean | tudo para sem ninguém saber |
| P18 | E-mails | A moldura e o envio dos e-mails que saem para a clínica e para o Jean. | clínica, Jean | mensagem errada |
| P19 | LGPD: exclusão, exportação e prazos | Excluir paciente e conta, baixar os dados e a limpeza diária pelos prazos de guarda. | clínica, paciente | dado de paciente (apagar demais ou de menos) |

## P01 · Site e contratação

**De ponta a ponta:**
1. o visitante chega (Google, anúncio, guia, prospecção com `?ref=`);
2. testa a assistente ao vivo (mini teste) ou pede demonstração pelo formulário;
3. toca em "Testar 7 dias grátis" ou num plano e vai ao contratar;
4. preenche os passos, aceita os Termos e o Anexo II e, se contratou, paga;
5. o cadastro nasce (`cadastro`) e o e-mail de onboarding é pedido ao P02.

**Peças:**
- **Site:** `index.html`, `contratar.html`, `teste.html`, `assistente-whatsapp-clinica/`, `404.html`, `privacidade.html`,
  `termos/2026-10-v1` a `v7` e `2026-11-v8`, `guias/` (a página Guias, o molde `guias/_fonte/molde.html` e os 6 guias
  publicados), o arquivo do Search Console `google2b7c7f402d3f3d85.html` e `assets/consentimento.js` (aviso de cookies,
  Consent Mode, chegada pelo anúncio, chat sob demanda).
- **Workflows:** 20 (Cadastro), 40 (Mini teste), 41 (E-mail e formulário).
- **Banco:** `cadastro` (dono; quase todos usam), `mini_teste`, `avisos_internos_dia`, `pedidos_demonstracao`; funções
  `rx_cadastro_novo`, `rx_mini_teste_*`, `rx_termos_vigente`, `rx_resend_assinatura`.
- **Integrações:** OpenAI (mini teste), Resend (e-mail recebido), BrasilAPI (CEP e CNPJ), Google Analytics, Chatwoot
  (chat do site), Asaas (pelo P11, no pagamento).

**Fronteiras:** entrega o cadastro ao P02 (onboarding) e ao P11 (cobrança, workflow 30); o formulário de demonstração
vai à Central (P13, Crescimento); o `?ref=` da prospecção vem do P14 (52, `/prospeccao-clique`); os preços vêm do P11
(`precos_oficiais.json`, cópia da tabela `precos`).

**Testes:** cenários `20_*` (16), `40_*` (3), `41_*` (15); no site, `contratar_fluxo`, `contratar_pagamento`,
`contratar_termos`, `contratar_termos_mudaram`, `consentimento_token`, `anuncio_analytics`, `index_csp`, `teste_csp`,
`documentos_csp`, `site_celular`, `site_identidade`, `guias_telas` e o `verificar_site.mjs`. **Sem teste:** o chat do
site de verdade (o Chatwoot é simulado) e o envio real ao Google.

**Mapa:** [site](site.md), [clientes](clientes.md) (20), [jornadas](jornadas.md) 4, 6 e 14.

## P02 · Onboarding e conexão do WhatsApp

**De ponta a ponta:**
1. o workflow 21 libera o onboarding e manda o link por e-mail;
2. a clínica preenche o onboarding (22 grava cadastro, FAQ e grade inicial);
3. abre o link de conexão e lê o QR (23, Evolution);
4. o WhatsApp conecta, a caixa do Chatwoot nasce e a assistente entra no ar (go-live);
5. depois, Conta › WhatsApp da clínica reconecta ou troca o número.

**Peças:**
- **Site:** `onboarding.html`, `conectar.html`.
- **Painel:** Conta › WhatsApp da clínica (`conta/whatsapp`).
- **Workflows:** 21 (Liberar onboarding), 22 (Receber onboarding), 23 (Conexão e go-live).
- **Banco:** `faq` (dono; 24 edita, 10 lê, 25 e 31 esvaziam); funções `rx_onboarding_preparar`, `rx_tabela_inserir`,
  `rx_conexao_*`, `rx_token_28`.
- **Integrações:** Evolution API, Chatwoot, Resend.

**Fronteiras:** recebe o cadastro do P01; entrega a clínica no ar ao P03; o 23 usa o estado em `estado_workflows`
(P17); a FAQ é editada pelo painel (P03, Assistente › Perguntas frequentes, pelo 24).

**Testes:** cenários `21_*` (1), `22_*` (7), `23_*` (17), o `22_onboarding_painel_teste.sql`; no site, `onboarding_csp`,
`conectar_csp`; no painel, `painel_sem_whatsapp`. **Sem teste:** a leitura do QR com a Evolution de verdade.

**Mapa:** [clientes](clientes.md) (20 a 23), [jornadas](jornadas.md) 4.

## P03 · Atendimento ao paciente pela IA

**De ponta a ponta:**
1. o paciente manda texto, áudio, foto ou PDF no WhatsApp da clínica (Evolution → Chatwoot → 10);
2. o 10 confere a assinatura, acha a clínica e o paciente, transcreve e lê o anexo;
3. a assistente responde com o que a clínica cadastrou (FAQ, valores, extras) e usa as ferramentas da agenda;
4. urgência ou pedido de pessoa: para, avisa a equipe e cria o chamado em "Precisa de você";
5. a resposta volta pelo Chatwoot; o uso é contado.

**Peças:**
- **Painel:** Assistente e as páginas dela (Sua clínica, Valores, Informações extras, Jeito de conversar, Urgência e
  equipe, Limites, O que ela faz, Perguntas frequentes) e Agenda › Documentos (`agenda/documentos`).
- **Workflow:** 10 (IA de atendimento).
- **Banco:** `nichos`, `documentos_recebidos`, `atendimento_chamados`, `uso_mensagens`; funções `rx_chamado_*`,
  `rx_marcar_conversou`, `rx_json_seguro`, `rx_retomada_reservar`, `rx_chatwoot_assinatura`, `rx_faq_painel`,
  `rx_faq_salvar`, `rx_pausa_minutos`.
- **Integrações:** Evolution API, Chatwoot, OpenAI.

**Fronteiras:** usa a agenda (P04, ferramentas `criar_agendamento` e `remarcar_agendamento`, `rx_agenda_regras`), os
pacientes (P06), a FAQ (P02), o link de pagamento (P08, `rx_pagamento_a_enviar`), o Reservio (P05,
`rx_reservio_info`), os recursos do plano (`rx_recursos`, P13 e P11) e a API (P16, `rx_aviso_registrar`); o "Precisa de
você" aparece em Hoje (P09).

**Testes:** cenários `10_*` (75), `10_agenda_regras_teste.sql`, `10_chamado_resposta_teste.sql`, `10_remarcar_teste.sql`,
`24_faq_painel_teste.sql`; no painel, `painel_faq`, `painel_precisam`, `painel_conversa`, `painel_pausa_acessos`.
**Sem teste:** a resposta real da OpenAI (o simulador devolve respostas fixas) e a transcrição de áudio de verdade.

**Mapa:** [atendimento](atendimento.md) (10), [jornadas](jornadas.md) 1, 9 e 10.

## P04 · Agenda e consultas

**De ponta a ponta:**
1. a clínica monta os horários (grade, regras, feriados, médicos e tipos, perguntas antes de agendar);
2. a assistente (P03) ou a equipe (Agenda › "Nova consulta") marca;
3. a consulta é remarcada, cancelada (com o motivo), marcada como "Chegou" ou "Faltou", ou importada de planilha;
4. o que muda na agenda vira aviso de evento (P16) e lembrete (P07).

**Peças:**
- **Painel:** Agenda (`agenda`), Agenda › Ajustes da agenda e as páginas dele (Horários de atendimento, Regras da agenda,
  Feriados, Médicos e tipos, Perguntas antes de agendar) e a importação por planilha (Integração e planilhas › Importar e
  Importações).
- **Workflow:** nenhum próprio; as ações da agenda passam pelo 24 (P09) e pelo 10 (P03).
- **Banco:** `agendamentos`, `grade_horarios`, `feriados_regras`, `feriados_config`, `medicos`, `tipos_consulta`,
  `grade_medicos`, `funcoes_medico`, `perguntas_preconsulta`, `respostas_preconsulta`, `importacoes_agenda`; funções
  `rx_agenda_*`, `rx_na_grade`, `rx_ocupado`, `rx_medico_agenda`, `rx_modo_medicos`, `feriado_nome`, `pascoa`,
  `rx_ts_ou_nulo`.

**Fronteiras:** é usado pelo P03 (marcar pela IA), P05 (Reservio), P07 (lembretes), P08 (pagamento por consulta),
P10 (assistente de gestão), P16 (API e avisos de eventos, gatilhos `rx_aviso_agenda_*`) e P19 (limpeza).

**Testes:** cenários `24_agenda_*` (27), `24_link_*` (15), `24_feriados_*`, `24_tipo_*`, `24_medico_*`,
`24_agenda_desfazer_teste.sql`, `24_feriados_uma_chave_teste.sql`; no painel, `painel_agenda_medico`,
`painel_chegou_faltou`, `painel_desfazer`, `painel_importar_agenda`. **Sem teste:** a agenda com muitas consultas no
mesmo horário de verdade (concorrência entre a IA e a equipe).

**Mapa:** [painel-novo](painel-novo.md) (seções 6 e 13), [banco](banco.md) (seções 2 e 3), [jornadas](jornadas.md) 2.

## P05 · Integração de agenda (Reservio e link)

**De ponta a ponta:**
1. a clínica liga o Reservio (ou cola o link de agendamento de outro sistema) em Agenda › Ajustes da agenda ›
   Integração e planilhas;
2. a cada 2 minutos o 12 lê e grava consultas no Reservio;
3. o que a equipe precisa fazer à mão vira pendência e aviso;
4. com o link, a assistente manda o link em vez de marcar.

**Peças:**
- **Painel:** Integração e planilhas (`agenda/horarios/integracao`), Reservio e "Link de agendamento do seu sistema".
- **Workflow:** 12 (Integração de agenda).
- **Banco:** `integracoes_agenda`, `integracao_pendencias`; funções `rx_reservio_info`, `rx_agenda_ligar_reserva`,
  `rx_paciente_achar_criar`.
- **Integração:** Reservio.

**Fronteiras:** grava na agenda (P04) e nos pacientes (P06); a IA (P03) lê o modo; usa a sessão do painel (P09,
`rx_painel_token`).

**Testes:** cenários `12_*` (59), `24_rsv_*`; no painel, `painel_reservio`. **Sem teste:** o Reservio de verdade.

**Mapa:** [atendimento](atendimento.md) (12).

## P06 · Pacientes

**De ponta a ponta:**
1. o paciente entra sozinho quando conversa com a assistente, ou a equipe cadastra à mão;
2. a equipe vê a lista e a ficha (consultas, contato, conversa);
3. junta duplicados e importa planilha (com desfazer em 7 dias).

**Peças:**
- **Painel:** Pacientes, a ficha, Organizar, Duplicados, Importar e Importações.
- **Workflow:** nenhum próprio; passa pelo 24 (P09) e pelo 10 (P03).
- **Banco:** `pacientes`, `pacientes_juntados`, `importacoes_pacientes`; funções `rx_paciente_*`, `rx_novo_paciente_id`,
  `rx_tel_chave`, `rx_tel_conversou_em`, `rx_texto_busca`, `rx_data_segura`, `rx_importacao_desfazer`.

**Fronteiras:** é usado pelo P03, P04, P05, P07, P10 e P16; a exclusão a pedido do titular é do P19.

**Testes:** cenários `24_paciente_*` (19); no painel, `painel_pacientes`. **Sem teste:** a importação de uma planilha
grande de verdade.

**Mapa:** [banco](banco.md) (seção 4), [jornadas](jornadas.md) 7.

## P07 · Lembretes e mensagens automáticas

**De ponta a ponta:**
1. a clínica liga em Assistente › Mensagens automáticas;
2. o 11 manda os lembretes nos horários escolhidos e trata a resposta (confirmar, cancelar);
3. a vaga cancelada vai para a fila de espera (Agenda › Lista de espera);
4. o 14 manda pesquisa, retorno e convites, dentro dos limites do dia.

**Peças:**
- **Painel:** Assistente › Mensagens automáticas (`assistente/automaticas`), Agenda › Lista de espera (`agenda/espera`).
- **Workflows:** 11 (Lembretes e fila de espera), 14 (Relacionamento).
- **Banco:** `fila_espera`, `relacionamento_envios`, `clinica_ultimo_envio`; funções `rx_lembrete_falhou`,
  `rx_reservar_envio`, `rx_marcar_envio`.
- **Integrações:** Chatwoot, Google (o link de avaliação no convite).

**Fronteiras:** lê a agenda (P04) e os pacientes (P06); manda o link de pagamento (P08, `rx_pagamento_link`); conta o
uso no P03 (`uso_mensagens`).

**Testes:** cenários `11_*` (4), `14_*` (3). **Sem teste:** os horários de envio ao longo de um dia inteiro.

**Mapa:** [atendimento](atendimento.md) (11 e 14), [jornadas](jornadas.md) 3.

## P08 · Pagamento das consultas

**De ponta a ponta:**
1. a clínica conecta o Asaas dela (aceite do termo);
2. a consulta marcada ganha o link de pagamento (na marcação ou no lembrete);
3. o Asaas avisa o pagamento e a consulta fica "Paga";
4. a clínica desconecta quando quiser.

**Peças:**
- **Painel:** Agenda › Ajustes da agenda › "Receber dos pacientes" (`agenda/horarios/pagamento`).
- **Workflow:** 32 (Pagamento das consultas).
- **Banco:** `integracoes_pagamento`, `pagamentos_consulta`, `pagamentos_reservas`; funções `rx_pagamento_*`,
  `rx_link_https`, `rx_valor_dinheiro`.
- **Integração:** Asaas da clínica.

**Fronteiras:** usa a agenda (P04, `rx_agenda_pago`); o aceite do termo vai para `aceites_documentos` (P09); a IA (P03)
e os lembretes (P07) mandam o link.

**Testes:** cenários `32_*` (25); no painel, `painel_link_pagamento`. **Sem teste:** o Asaas de verdade da clínica.

**Mapa:** [financeiro](financeiro.md) (32).

## P09 · Painel da clínica (entrada, conta, equipe)

**De ponta a ponta:**
1. o dono cria a senha e entra (e-mail, senha e código), com "Lembrar este aparelho";
2. Hoje mostra o estado, os Primeiros passos, "Precisa de você", as consultas e os números;
3. Resultados mostra o que a assistente fez;
4. Conta: contato, equipe (convidar e remover), acessos recentes, "O que mudou", ajuda e o tour;
5. todas as telas do painel chamam o 24 (que confere quem pode o quê).

**Peças:**
- **Site:** `autoedicao.html` (leva ao painel), `painel/index.html` e as fontes em `painel/fonte/` (montadas pelo
  `painel_montar.mjs`), `painel/tour.js`, `painel/app.js`, `painel/sw.js`, `painel/faq.js`.
- **Painel:** a entrada, Hoje, Resultados, Conta, Conta › Contato e responsável técnico, Equipe, Acessos recentes e
  "O que mudou no painel".
- **Workflows:** 24 (Painel do cliente: o backend de todas as telas; as partes de agenda, pacientes, assistente e
  pagamento são revistas nos pacotes delas), 29 (Entrada do painel).
- **Banco:** `painel_usuarios`, `painel_desafios`, `painel_sessoes`, `painel_aparelhos`, `painel_registro`,
  `painel_codigos`, `painel_reenvios`, `painel_push`, `aceites_documentos`; funções `rx_painel*` (entrada, sessão,
  código, equipe, permissão `rx_painel_pode`, níveis `rx_painel_acao_nivel`, cadastro `rx_painel_cadastro_gravar`,
  tour `rx_painel_tour`, Termos `rx_painel_termos`).
- **Integrações:** Resend (código de entrada), notificações no aparelho (Web Push).

**Fronteiras:** o 24 é a porta de P03, P04, P05, P06, P07, P08, P10 (conta/gestao) e P11 (conta/assinatura); a
Central (P13) encerra acessos (`link_painel_novo`) e troca o e-mail do dono; os e-mails usam a moldura do P18; a
exclusão da conta e o "Baixar meus dados" são do P19.

**Testes:** cenários `24_*` (131 no total, dos quais os de abrir, salvar, código, equipe, registro, reenviar, plano e
indicadores são deste pacote) e `29_*` (69); no painel, `painel_entrada`, `painel_equipe`, `painel_tour`,
`painel_troca`, `painel_revisitar`, `painel_p1`, `painel_csp`, `painel_alcance` e o `verificar_site.mjs` (limite de
400 KB, P12). **Sem teste:** as notificações no aparelho de verdade e o "Instale o painel" no iPhone.

**Mapa:** [painel-novo](painel-novo.md), [clientes](clientes.md) (24 e 29), [painel](painel.md).

## P10 · Assistente de gestão

**De ponta a ponta:**
1. o dono pergunta pelo WhatsApp dele ou pelo chat do painel (Conta › Assistente de gestão);
2. o 13 lê a agenda, os resultados e os documentos;
3. se o dono permitiu, propõe a mudança (marcar, remarcar, bloquear) e só muda com "Confirmar";
4. manda o resumo do dia.

**Peças:**
- **Painel:** Conta › Assistente de gestão (`conta/gestao`) e o chat (`painel/fonte/12_chat.js`).
- **Workflow:** 13 (Assistente do dono).
- **Banco:** nenhuma tabela própria; usa `estado_workflows` (P17), `painel_codigos` (P09) e a agenda; funções
  `rx_painel_codigo_*`, `rx_cadastro_sem_token`, `rx_cadastro_painel_aberto`.
- **Integrações:** Evolution API, Chatwoot, OpenAI.

**Fronteiras:** muda a agenda (P04) e lê pacientes (P06) e documentos (P03); usa a sessão do painel (P09).

**Testes:** cenários `13_*` (23); no painel, `painel_chat_confirmar`. **Sem teste:** a resposta real da OpenAI.

**Mapa:** [atendimento](atendimento.md) (13), [jornadas](jornadas.md) 8.

## P11 · Cobrança e assinatura da RXSync

**De ponta a ponta:**
1. o 30 cria o cliente, a assinatura e a taxa (Implantação completa, quando marcada) no Asaas da RXSync;
2. o Asaas avisa pagamento ou atraso e o 30 grava;
3. o 31, todo dia às 8h10, cuida de atraso, suspensão, reativação, troca de valor e cancelamento;
4. a cada 15 minutos o 31 executa a fila de pedidos da Central ao Asaas;
5. a clínica vê e troca o plano em Conta › Plano e pagamento.

**Peças:**
- **Painel:** Conta › Plano e pagamento (`conta/assinatura`).
- **Workflows:** 30 (Cobrança Asaas), 31 (Gestão de assinantes).
- **Banco:** `precos` (os preços oficiais), `asaas_eventos_vistos`, `asaas_fotos`; funções `rx_precos`,
  `rx_preco_oficial`, `rx_taxa_implantacao`, `rx_plano*`, `rx_asaas_*`, `rx_cobrar_agora_pode`,
  `rx_cadastro_campos_contrato`, `rx_cadastro_plano_desce`.
- **Integrações:** Asaas da RXSync, Resend.

**Fronteiras:** recebe o cadastro do P01; a fila `central_pedidos_asaas` e os combinados são da Central (P13); o 31
encerra contratos e apaga dados junto do P12 e do P19 (`rx_clinica_apagar`); os preços vão ao site (P01) e à
prospecção (P14).

**Testes:** cenários `30_*` (21), `31_*` (23), `30_pix_fora_do_asaas_teste.sql`. **Sem teste:** o Asaas de verdade
(produção).

**Mapa:** [financeiro](financeiro.md) (30 e 31), [planos](planos.md), [clientes](clientes.md) (ciclo de vida).

## P12 · Teste grátis e fim de contrato

**De ponta a ponta:**
1. o teste começa quando a assistente entra no ar e libera o Gestão;
2. a jornada do teste manda os e-mails dos dias e o "Atendendo só no teste";
3. no fim, o teste encerra ou vira contrato (pagou);
4. no fim do contrato, a clínica pode pedir as conversas (cláusula 19.2);
5. 15 dias depois, os dados de atendimento saem (com o P19).

**Peças:**
- **Painel:** Conta › Dados do contrato (`conta/contrato`).
- **Workflow:** 25 (Controle do teste grátis).
- **Banco:** `conversas_envios`; funções `rx_teste_*`, `rx_contrato_parado_encerrar`, `rx_conversas_pegar`,
  `rx_conversas_resultado`.
- **Integrações:** Asaas, Evolution, Chatwoot, Resend.

**Fronteiras:** usa a cobrança (P11, o 31 cancela e manda as conversas), a Central (P13, "Enviar conversas") e a limpeza
(P19, `rx_clinica_apagar`).

**Testes:** cenários `25_*` (20), `25_teste_gestao_teste.sql`; no painel, `painel_fim_contrato`. **Sem teste:** a
jornada do teste ao longo dos 7 dias com datas reais.

**Mapa:** [clientes](clientes.md) (25), [jornadas](jornadas.md) 5 e 11.

## P13 · Central RXSync

**De ponta a ponta:**
1. o Jean entra (e-mail, senha e código no e-mail de cadastro) e o aparelho fica lembrado;
2. Hoje mostra o que precisa dele; Clientes abre a ficha (cadastro, recursos, cobrança, situação, ações);
3. Financeiro, Avisos, Crescimento, Métricas, Uso e limites, Agregados, Segurança e Ajustes;
4. a IA da Central responde e propõe mudanças que só valem com "Confirmar";
5. o 05 coleta WhatsApp, GitHub e números do dia.

**Peças:**
- **Site:** `central/index.html` e as fontes em `central/fonte/` (montadas pelo `central_montar.mjs`).
- **Central:** a entrada, Hoje, Clientes (lista, ficha e dados protegidos), Financeiro, Avisos, Crescimento, Métricas,
  Uso e limites, Agregados de pacientes, Segurança, Ajustes da Central, Mais e o assistente ao lado.
- **Workflows:** 04 (Central do administrador), 05 (Coleta da central), 06 (Assistente da Central).
- **Banco:** `central_acesso`, `central_desafios`, `central_sessoes`, `central_registro`, `central_config`,
  `central_lembrancas`, `central_aparelhos`, `central_recuperacao`, `central_push`, `central_ia_pedidos`,
  `central_ia_propostas`, `central_whatsapp`, `central_github`, `indicadores_dia`, `recursos_liberados`,
  `aceites_registro`, `combinados_comerciais`, `central_pedidos_asaas`; funções `rx_central*` (as telas, as ações,
  os níveis, a IA, a entrada), `rx_recursos*`, `rx_clinica_nunca_pagou`, `rx_clinica_teste_*`.
- **Integrações:** Resend (código), OpenAI (IA da Central), GitHub e Evolution (coleta), Web Push.

**Fronteiras:** a fila ao Asaas é executada pelo 31 (P11); os avisos vêm do 02 (P17); as abas Prospecção (P14),
Demonstrações (P15), API (P16) e Saúde do sistema (P17) moram na Central mas são desses pacotes; encerra acessos do
painel (P09).

**Testes:** cenários `04_*` (192, dos quais 63 da prospecção e 19 das demonstrações), `05_*` (2), `06_*` (10),
`04_avisos_app_notificacoes_teste.sql`, `04_clinicas_excluir_teste.sql`, `04_termos_v7_teste.sql`,
`trava_email_teste.mjs`; na Central, `central_telas`, `central_acoes`, `central_assistente`, `central_lembrar`,
`central_avisos_app`, `central_csp`, `painel_alcance` (parte da Central). **Sem teste:** a Central instalada no iPad e
as notificações no aparelho de verdade.

**Mapa:** [central](central.md), [central-design](central-design.md).

## P14 · Prospecção

**De ponta a ponta:**
1. o Jean monta públicos, campanhas, conjuntos e anúncios e conecta os números `prospec-` (54);
2. o 50 busca no Google Maps (SerpAPI) e qualifica os contatos;
3. o 51 confere o WhatsApp e dispara, dentro das travas;
4. o 52 trata as respostas com a IA, o SAIR e a passagem para o Jean;
5. o 53 mede, classifica, aplica as regras e sugere melhorias.

**Peças:**
- **Central:** Prospecção (Início, Públicos, Leads, Conversas, Números e o "Mais": Relatórios, Buscas, Regras, Custos).
- **Workflows:** 50 (Busca de leads), 51 (Disparo), 52 (Respostas e IA), 53 (Rotinas e medição), 54 (Números de
  WhatsApp).
- **Banco:** as 28 tabelas `prosp_*`; funções `rx_prosp_*` e `rx_central_prosp*`.
- **Integrações:** SerpAPI (Google Maps), Evolution API (só instâncias `prospec-`), OpenAI.

**Fronteiras:** a tela mora na Central (P13, pelo 04); o clique no link (`?ref=`) chega ao site (P01); o cliente que
contrata vem do P01 e do P11 (o 53 lê cadastro e pagamento); os preços vêm do P11.

**Testes:** cenários `50_*` (18), `51_*` (22), `52_*` (33), `53_*` (14), `54_*` (13) e os 63 `04_prosp_*`; na Central,
`central_conversas` e a parte da prospecção do `central_acoes`. **Sem teste:** a SerpAPI e a Evolution de verdade.

**Mapa:** [marketing](marketing.md).

## P15 · Demonstrações

**De ponta a ponta:**
1. o Jean cria o link em Central › Demonstrações (ou a partir do lead);
2. manda pelo WhatsApp dele;
3. o médico abre a entrada, o app do paciente, a central, o escopo e o manual;
4. o uso volta para a Central (visitas, telas, escopo marcado).

**Peças:**
- **Site:** `demo/clinica/` (entrada, `app/`, `central/`, `escopo/`, `manual/` e `comum/`).
- **Central:** Demonstrações.
- **Workflow:** 43 (Demonstração por link).
- **Banco:** `demonstracoes`, `demonstracao_visitas`, `demonstracao_eventos`, `demonstracao_escopo`,
  `demonstracao_envios`; funções `rx_demonstracao_*`, `rx_central_demonstracoes`.

**Fronteiras:** a tela mora na Central (P13); o lead vem da prospecção (P14); a limpeza é do P19
(`rx_demonstracao_limpar`).

**Testes:** cenários `43_*` (19) e os 19 `04_dem_*`; no site, `demo_clinica_telas`, `demo_registro`. **Sem teste:** o
envio pelo WhatsApp do Jean (é manual).

**Mapa:** [marketing](marketing.md) (Demonstrações por link), [demonstracao-dados](demonstracao-dados.md),
[site](site.md) (43).

## P16 · API Enterprise

**De ponta a ponta:**
1. a Central cria a chave da clínica Enterprise;
2. o sistema da clínica chama `/webhook/api` (26) para ler e mudar agenda e configurações e pedir mensagens;
3. o 28 manda as mensagens pedidas;
4. o 27 manda os avisos de eventos, assinados, ao destino da clínica.

**Peças:**
- **Central:** API (Enterprise).
- **Workflows:** 26 (API para extensões), 27 (Avisos de eventos), 28 (Envio de mensagens).
- **Banco:** `api_chaves`, `api_uso`, `api_envios`, `avisos_destinos`, `avisos_saida`, `avisos_teste_recebidos`;
  funções `rx_api_*`, `rx_aviso_*`, `rx_hmac_sha256`, `rx_nao_contatar`.
- **Integração:** o sistema da clínica Enterprise; Chatwoot (envio).

**Fronteiras:** lê e muda a agenda (P04) e os pacientes (P06); os gatilhos da agenda geram os avisos; a chave é criada
pela Central (P13).

**Testes:** cenários `26_*` (5), `27_*` (2), `28_*` (2). **Sem teste:** o sistema da clínica de verdade recebendo os
avisos.

**Mapa:** [clientes](clientes.md) (26 a 28), [jornadas](jornadas.md) 13.

## P17 · Sistema: publicação, avisos internos e falhas

**De ponta a ponta:**
1. o Merge na `main` publica os SQL novos (00) e os workflows alterados (GitHub Actions);
2. todo dia a cópia do n8n volta para `n8n/` (`[backup]`);
3. a falha de qualquer workflow vai ao 01 e vira alerta;
4. o 02 grava cada aviso interno em Central › Avisos, manda as notificações e o e-mail dos urgentes;
5. Central › Saúde do sistema mostra falhas, SQL aplicados, WhatsApp e integrações.

**Peças:**
- **Central:** Saúde do sistema.
- **Workflows:** 00 (Aplicar SQL), 01 (Alerta de erro), 02 (Avisos).
- **Banco:** `config_segredos`, `deploy_sql`, `conferencias_sql`, `estado_workflows`, `central_avisos`,
  `central_falhas`; funções `rx_aplicar_sql`, `rx_publicacao`, `rx_central_aviso_gravar`, `rx_central_falha_gravar`,
  `rx_push_*`.
- **Repositório:** as Actions (`conferir`, `publicar`, `backup`, `central`, `etiquetas`), `scripts/` daqui
  (`verificar.mjs`, `rodar_testes.mjs`, `rodar_cenarios.mjs`, `simular_workflow.mjs`, a publicação e o backup) e, no
  site, os montadores e o `verificar_site.mjs` (as peças de base do front, como o `assets/ancora/`, ficam com este
  pacote como dono técnico).
- **Integrações:** GitHub (OIDC do 00), Resend, Web Push.

**Fronteiras:** todos os pacotes mandam avisos pelo 02 e falhas pelo 01; a Central (P13) mostra; `estado_workflows`
é usado pelo 10, 13, 23 e 03.

**Testes:** cenários `00_*` (9), `01_*` (5), `02_*` (13), `testar_assinaturas.mjs`, `testar_publicacao.mjs`,
`conferir_publicacao.mjs`, `vapid_teste.mjs`; os próprios verificadores. **Sem teste:** a publicação contra o n8n de
verdade (só na `main`).

**Mapa:** [sistema](sistema.md), [inventário](../inventario.md).

## P18 · E-mails

**De ponta a ponta:**
1. um workflow (20, 21, 22, 23, 25, 29, 30, 31, 02, 04) monta o e-mail com a moldura da P12;
2. o Resend envia para o endereço do banco;
3. o e-mail recebido pela RXSync chega ao 41 (P01).

**Peças:**
- **Workflow:** nenhum próprio (cada e-mail sai do workflow do seu pacote).
- **Banco:** nenhuma tabela; funções `rx_email_moldura`, `rx_email_visual`, `rx_email_painel_novo`,
  `rx_central_email`, `rx_painel_email`.
- **Site:** o logo `assets/email/rxsync-email.png`.
- **Integração:** Resend.

**Fronteiras:** é usado por P01, P02, P09, P11, P12, P13 e P17; o conteúdo de cada e-mail é do pacote que o manda,
a moldura e o envio são daqui.

**Testes:** `29_emails_painel_novo_teste.sql`, `29_emails_visual_teste.sql` e o `verificar.mjs` (moldura da P12 e o
destino só do banco). **Sem teste:** a aparência no Gmail e no Mail do iPhone (olho humano).

**Mapa:** [painel-novo](painel-novo.md) (seção 4), [clientes](clientes.md) e [financeiro](financeiro.md) ("E-mails no
visual novo").

## P19 · LGPD: exclusão, exportação e prazos

**De ponta a ponta:**
1. o titular pede e a clínica exclui o paciente (Pacientes › (o paciente));
2. o dono pede o cancelamento e a exclusão da conta pelo link de 24 horas (`conta-excluir.html`);
3. o dono baixa os dados da clínica (Conta › Dados e contrato › Baixar meus dados);
4. o 03, todo dia, apaga o que passou do prazo de guarda (5 anos do cadastro, conversas, registros, demonstrações).

**Peças:**
- **Site:** `conta-excluir.html`.
- **Painel:** Baixar meus dados (`conta/dados`).
- **Workflow:** 03 (Limpeza de dados).
- **Banco:** `pacientes_exclusoes`, `conta_exclusoes`; funções `rx_paciente_excluir`, `rx_conta_exclusao_*`,
  `rx_painel_dados_exportar`, `rx_clinica_apagar`, `rx_limpeza_prazos`, `rx_cadastro_cinco_anos`,
  `rx_cadastro_campos_pessoais`, `rx_chatwoot_antigos_*`, `rx_central_limpar`.
- **Integrações:** Chatwoot (contatos antigos), Evolution.

**Fronteiras:** apaga dados de todos os pacotes de dados (P03 a P08, P13, P14, P15); a exclusão da conta encerra o
contrato pelo P11; o fim do contrato é do P12.

**Testes:** cenários `03_*` (12); no site, `conta_excluir`. **Sem teste:** a limpeza dos 5 anos com datas reais de
cadastro antigo (só cenários com datas simuladas).

**Mapa:** [banco](banco.md) (seção 10), [jornadas](jornadas.md) 11 e 12, [`docs/lgpd/`](../lgpd/).

## Conferência

Conferido com o banco-modelo dos cenários, a pasta `n8n/` e os arquivos do site em 02/11/2026:

| Peça | Total | Com dono | Fora do escopo |
| --- | --- | --- | --- |
| Workflows | 34 | 33 | 1 (42) |
| Tabelas | 114 | 109 | 5 (`demo_*`) |
| Páginas do site (`.html`, fora `demo/drandrepontes/` e os 6 guias montados) | 30 | 30 | — |
| Telas do painel | 36 com rota própria, mais a entrada, o chat e as 5 páginas da Assistente | todas | — |
| Telas da Central | 17 (a entrada, as 14 seções, Mais e o assistente ao lado) | todas | — |

- **Nenhuma peça ficou sem pacote.**
- **Nenhuma peça está em dois.**
- **As peças compartilhadas têm um dono e os outros só usam:**
  - `cadastro`: dono P01, usam quase todos;
  - `faq`: dono P02, usam P03, P12 e P19;
  - o workflow 24: dono P09, usam P03 a P08, P10 e P11;
  - `estado_workflows`: dono P17, usam P02, P03, P10 e P19;
  - `central_avisos`: dono P17, usa P13;
  - `central_pedidos_asaas`: dono P13, usa P11;
  - `aceites_documentos`: dono P09, usa P08;
  - `uso_mensagens`: dono P03, usam P07, P10 e P16;
  - `precos`: dono P11, usam P01, P09, P13 e P14.

## Peças mortas ou sem uso (só o fato)

- **Tabelas:**
  - `central_aparelhos` (Face ID da Central, sem uso desde o `sql/048`);
  - `central_recuperacao` (códigos de recuperação do app autenticador, que saiu no `sql/083`, DEC-186);
  - `conferencias_sql` (gravada só pelos SQL 023 e 026, lida só à mão);
  - `avisos_teste_recebidos` (gravada pelo 27, ninguém lê);
  - `nichos` e `feriados_regras` (ninguém grava pelo sistema; só SQL ou Adminer; são lidas).
- **Funções:**
  - `rx_planilha_atualizar` e `rx_planilha_inserir` (aposentadas);
  - `rx_prosp_creditos_mes` (ninguém chama);
  - as do Face ID da Central (`rx_central_faceid_*`, `rx_central_aparelho_chave`);
  - as do app autenticador (`rx_totp_codigo`, `rx_base32`, `rx_central_totp_*`, `rx_central_recuperacao_usar`), sem
    uso desde o `sql/083`.
- **Site:** `assets/favicon-rxsync.png.PNG` (só o app do paciente da demonstração aponta para ele) e `docs/mapa/painel.md`
  (descreve o painel de antes do `/painel/`, mantido como registro).

## Ordem sugerida do pente fino

Do maior peso para o menor. Tamanho: pequeno (até meio dia), médio (cerca de um dia), grande (mais de um dia).

| Ordem | Pacote | Tamanho |
| --- | --- | --- |
| 1 | P03 Atendimento ao paciente pela IA | grande |
| 2 | P11 Cobrança e assinatura da RXSync | grande |
| 3 | P04 Agenda e consultas | grande |
| 4 | P08 Pagamento das consultas | médio |
| 5 | P07 Lembretes e mensagens automáticas | médio |
| 6 | P06 Pacientes | médio |
| 7 | P19 LGPD: exclusão, exportação e prazos | médio |
| 8 | P12 Teste grátis e fim de contrato | médio |
| 9 | P02 Onboarding e conexão do WhatsApp | médio |
| 10 | P01 Site e contratação | médio |
| 11 | P09 Painel da clínica (entrada, conta, equipe) | grande |
| 12 | P05 Integração de agenda (Reservio e link) | médio |
| 13 | P16 API Enterprise | médio |
| 14 | P17 Sistema: publicação, avisos internos e falhas | médio |
| 15 | P13 Central RXSync | grande |
| 16 | P14 Prospecção | grande |
| 17 | P10 Assistente de gestão | pequeno |
| 18 | P18 E-mails | pequeno |
| 19 | P15 Demonstrações | pequeno |
