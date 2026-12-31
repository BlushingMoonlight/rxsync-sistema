# Pesquisa de design: o site e o painel do RXSync

O que é: a pesquisa de design profunda que o ADR 0004 do documento Padrões da operação pede antes das pranchetas em HTML do novo
site e do novo painel da clínica. Para quem: o Jean (que aprova) e a sessão que vai desenhar as pranchetas depois da
Fase 4. É só documento: nada de código, nada de prancheta.

- Data da pesquisa: 02/12/2026 (horário de Brasília). "Acesso" nas tabelas é esta data.
- Ponto de partida lido no repositório: `docs/front/metodo.md` (as 23 regras), `docs/front/plano.md` (P1, P7, P9, P12,
  P13), `docs/mapa/painel-novo.md` (árvore, dicionário, seção 11), `docs/mapa/site.md`, `docs/mapa/central.md`, o
  `CLAUDE.md` do `rxsync-website`, o `assets/ancora/tokens.css`, o `index.html` de hoje e as fontes do painel
  (`painel/fonte/`).
- Regra desta pesquisa: nenhuma fonte, número, cliente ou depoimento inventado. Onde a página não abriu ou não dizia,
  está escrito "não achei" ou "não consegui abrir". Fonte sem data leva [sem data].

## 0. O que o RXSync é hoje, em uma página

- **Site** (`index.html`): título "Sua clínica responde e marca consultas no WhatsApp"; uma chamada só ("Testar 7 dias
  grátis, sem cartão") e o link para pedir demonstração; ordem da P7: topo, faixa de confiança, teste da assistente,
  calculadora, como funciona (3 passos), o que ela faz, o painel da clínica, segurança, planos com preço visível
  (R$ 299, R$ 599, anual), dúvidas (19, também em FAQPage) e chamada final. Depoimentos escondidos até haver reais
  (DEC-167). O título tem digitação animada e uma grade de pontos que reage ao dedo (`canvas`), desligadas com
  "Reduzir movimento".
- **Painel** (`/painel/`): 4 áreas na barra (Hoje, Agenda, Pacientes, Assistente) mais Conta; Hoje (molde A) mostra,
  nesta ordem, o estado da conta, os primeiros passos, "precisa de você", as consultas de hoje, amanhã e os 3 números do
  mês (`painel/fonte/06_hoje.js`). 8 moldes (A a H), no máximo 2 níveis abaixo da seção, uma ação principal por tela.
- **Âncora** (`assets/ancora/tokens.css`): branco predominante, marca petróleo `#0A5148` só no botão principal, link,
  foco e selecionado; verde só para "deu certo"; Inter 400/500/600, corpo de 16 px, nada abaixo de 12 px; alvos de
  44 px (48 no principal); cantos 6/8/12/16; sombra só no que flutua; escuro só pela escolha da pessoa; movimento de
  200 ms (o "Salvo" 450 ms).
- **Central**: o painel do Jean, fora do redesenho público, mas montada sobre os mesmos tokens e as mesmas 23 regras
  (árvore própria na DEC-191: barra de baixo no celular, trilho no iPad em pé, menu lateral a partir de 1024 px).

Fontes da seção 0: só os arquivos do repositório citados acima (lidos em 02/12/2026).

---

## 1. Concorrentes e referências do mercado

Foram procuradas 10 empresas: 6 softwares de gestão de clínica no Brasil, 1 healthtech de secretária com IA e 3
ferramentas de atendimento por WhatsApp. Abriram 8: a página da Feegow deu erro nas três tentativas (só fontes de
terceiros) e o site oficial do Dr. IAgenda não foi achado. O "o que o painel mostra primeiro" só pôde ser visto
onde a própria página de venda mostra uma imagem ou descreve o painel; nenhum painel foi aberto por dentro (exigiria
conta).

### 1.1 Doctoralia (página para profissionais)

- **Promessa:** "Conecte-se a 33 milhões de pacientes": a promessa é visibilidade e agendamento num marketplace, não
  atendimento.
- **Chamada:** formulário no topo; botões "Conhecer Doctoralia Pro" e "Saiba mais"; no fim, a "sessão gratuita".
- **Preço:** não aparece na página; só um link "Preços".
- **Prova:** "Mais de 280.000 clientes", nota "4.8" sem dizer de onde, um depoimento de médica com nome e
  especialidade, e a ISO/IEC 27001. Alguns contadores apareceram como "0" ou "+0" na leitura (provavelmente carregam
  por script).
- **IA e WhatsApp:** IA no "Noa Notes" (resumo da consulta); WhatsApp não é citado, só "lembretes automáticos".
- **Painel:** a agenda "ativa 24h" é o centro do discurso.
- **Copiar como princípio:** dizer o tamanho da prova junto com a origem (eles não dizem a origem da nota; o RXSync
  deve dizer). **Evitar:** número sem fonte e contador que aparece "0" quando o script falha.

### 1.2 iClinic (Afya)

- **Promessa:** "Gestão clínica e prontuário eletrônico" e "Completo como você precisa. Simples como deve ser."
- **Chamada:** "Quero testar gratuitamente" (e "Fale conosco"); repetida como "Testar grátis por 5 dias", sem cartão.
- **Ordem:** promessa → IA → agenda → depoimentos → planos → chamada final.
- **Preço:** visível na página: "A partir de R$ 99/mês por profissional", 4 planos (R$ 99, 129, 169 e 299), alternância
  mensal e anual, um plano marcado "Mais escolhido", e o adicional de WhatsApp "a partir de R$ 29,90/mês" dito na
  mesma seção.
- **Prova:** 3 depoimentos de médicos com nome e especialidade; "mais de 70 mil profissionais de saúde", sem fonte.
- **IA e WhatsApp:** "IA inclusa em todos os planos, sem módulos cobrados à parte" (transcrição e resumo); WhatsApp em
  lembretes e confirmações.
- **Painel:** "Agenda por dia, semana e profissional" e a sala de espera com o status de cada paciente.
- **Copiar:** preço na página, com o adicional escrito ao lado do preço (bate com o art. 2º, IV, do Decreto 7.962/2013).
  **Evitar:** o selo "Mais escolhido" sem dizer de onde vem a escolha.

### 1.3 Feegow (comprada pela Doctoralia)

- **Não consegui abrir** `feegow.com`, `feegow.com.br` nem `www.feegow.com.br` (erro 503 nas três tentativas, em
  02/12/2026). O que segue é de terceiros: o Medicina S/A descreve "mais de 200 funcionalidades", prontuário com IA,
  telemedicina e convênios (TISS); o WhatsApp aparece numa extensão da loja do Blip para lembretes e confirmações; a
  compra pela Doctoralia foi noticiada pelo Startups. Sem preço público encontrado.
- **Lição:** o mercado junta "agenda + prontuário + financeiro + convênio" num só produto. O RXSync não faz prontuário
  nem convênio; o site precisa dizer o que **não** faz, cedo, para não ser comparado no item errado.

### 1.4 Amigo (Amigo Tech)

- **Promessa:** "Você cuida de seus pacientes. Nós cuidamos de todo o resto".
- **Chamada:** "Agendar demonstração" (venda conduzida por pessoa).
- **Preço:** "A partir de R$169 por profissional/mês", plano de 12 meses, implantação à parte, numa campanha "Black
  November" válida até 30/11/2026 (a página ainda mostrava a campanha vencida em 02/12/2026).
- **Prova:** "mais de 65 mil profissionais de saúde", um depoimento de médica com especialidade, logos de clínicas.
- **IA e WhatsApp:** "Agendamento inteligente", "Chat clínico com IA", confirmação por WhatsApp, SMS e e-mail.
- **Painel:** "Central de agendamento inteligente" e "Relatórios e dashboards em tempo real", com imagem de agenda.
- **Copiar:** a implantação escrita junto do preço. **Evitar:** oferta com prazo que fica no ar depois de vencer
  (problema de CDC, art. 37, publicidade enganosa).

### 1.5 Ninsaúde

- **Promessa:** "Software para clínicas, do telefone ao caixa."
- **Chamada:** "Agendar demonstração"; secundária "Ver planos e preços".
- **Ordem:** promessa → prévia da agenda (08:00 às 16:00, com "Retorno", "Consulta", "Exame") → "Um dia na clínica"
  (linha do tempo) → números e logos → depoimentos → "Pronto para começar?".
- **Preço:** não na página inicial; "Secretárias e administradores não pagam licença."
- **Prova:** "Mais de 5 mil usuários da saúde em dez países" (sem fonte externa); 5 avaliações de 5 estrelas com nome e
  cargo.
- **IA e WhatsApp:** "A Maria, secretária com inteligência artificial, atende as ligações e marca direto na agenda";
  confirmação por SMS ou WhatsApp por parceiros, com a nota de que "podem ser aplicados custos adicionais".
- **Painel:** mostra a **agenda do dia** como primeira imagem.
- **Copiar:** a linha do tempo "um dia na clínica" (conta o produto pela rotina da secretária, sem jargão) e a nota de
  custo extra escrita perto da promessa. **Evitar:** estrelas sem dizer onde a avaliação foi feita.

### 1.6 Clinicorp (odontologia)

- **Promessa:** "O melhor software odontológico com IA para clínicas e consultórios" (citação do concorrente; o
  RXSync não pode usar "melhor", regra 22 do método).
- **Chamada:** "Fale com um especialista" e "Ver planos".
- **Ordem:** promessa → depoimentos logo no início → vantagens → números e selos → IA → agenda e painel → planos.
- **Preço:** a tabela de planos não mostra valores; eles aparecem só nas perguntas frequentes (cerca de R$ 149,90 e
  R$ 369,90 por mês).
- **Prova:** um depoimento diz "aproximadamente 100% de crescimento"; números sem fonte (32 mil clínicas, 500 milhões
  de agendamentos); Reclame AQUI e "4,4 com 521 avaliações no Google".
- **IA e WhatsApp:** "Agentes Clinicorp IA", "o time digital de relacionamento da clínica com o paciente pelo
  WhatsApp", confirmam, respondem 24/7 e fazem retorno.
- **Painel:** "Dashboard Analítico" com ocupação da agenda, metas, receita e faturamento.
- **Evitar:** preço escondido na pergunta frequente; depoimento com resultado em porcentagem (no RXSync, isso esbarra
  na regra 22 e, se o depoente for médico, no art. 11 da Res. CFM 2.336/2023; ver seção 4).

### 1.7 Simples Dental

- **Promessa:** "O melhor software odontológico do Brasil" (citação), com o subtítulo "Agora, com Secretária IA faça
  agendamentos 24/7 via WhatsApp".
- **Chamada:** "Teste grátis por 7 dias", "Não precisa de cartão de crédito" (igual à do RXSync), e "Fale com um
  especialista".
- **Preço:** não na página; faixa de promoção e "Sem taxas escondidas".
- **Prova:** a nota do Reclame Aqui vem **com o período** ("Considerando o desempenho dos últimos 6 meses"); as notas
  das lojas de aplicativo; outros números sem fonte ("+60mi" pacientes); depoimento com "faturamento cresceu cerca de
  25%".
- **Painel:** "Gerencie a sua clínica pelo computador, celular ou tablet, onde e quando quiser."
- **Copiar:** a prova com a origem e o período escritos ao lado. **Evitar:** dois botões principais competindo no topo.

### 1.8 Dr. IAgenda (secretária com IA para médicos)

- **Não achei o site oficial** pela busca. A reportagem do IT Forum descreve uma healthtech de agendamento com IA
  generativa, criada em fevereiro de 2025 por uma médica. No Reclame Aqui aparecem reclamações sobre cobrança depois do
  pedido de cancelamento (relatos de usuários, não verificados).
- **Lição para o desenho:** o ponto mais sensível de quem vende IA para clínica é **sair**. O caminho de cancelar
  precisa ser visível e curto (Decreto 7.962/2013, art. 4º, V; seção 4), e o painel do RXSync já tem "Cancelar e
  excluir" com nível de confirmação 3.

### 1.9 respond.io (atendimento multicanal com IA, página de saúde)

- **Promessa:** "Amplie o engajamento de pacientes e clientes em todos os canais".
- **Chamada:** "Fale com o time de vendas" e "Teste grátis".
- **Preço:** não na página.
- **Prova:** números **atribuídos a clientes com nome** ("50%" de primeira resposta mais rápida, da Praga Medica;
  "18x" mais agendamentos, da EMAX), sem método.
- **IA e passagem para pessoa:** a IA "responde primeiro" e passa a conversa para a equipe nas consultas e no
  fechamento.
- **Copiar:** deixar a passagem para a equipe como parte da promessa (o RXSync já tem "passagem para a equipe" na faixa
  de confiança). **Evitar:** número de resultado; no RXSync, a regra 22 proíbe promessa de resultado.

### 1.10 Kommo (CRM de WhatsApp, página de saúde)

- **Promessa:** "CRM de Whatsapp para saúde" e "Consiga mais reservas e faça sua clínica crescer".
- **Chamada:** "Testar a Kommo grátis" (14 dias).
- **Preço:** não na página; link "Ver preços de planos".
- **Prova:** um depoimento com "aumentamos as vendas em 30%".
- **Painel:** sem imagem; fala de campanhas e "ROI de cada campanha".
- **Lição:** ferramentas genéricas falam de **vendas e funil**; a clínica médica não pode anunciar assim (Res. CFM
  2.336/2023, art. 11, XVI, autopromoção). O tom do RXSync, de agenda e tempo da equipe, é o certo para o setor.

### 1.11 O que se repete e o que o RXSync tira disso

| Padrão do mercado | Quantos dos 8 abertos | Para o RXSync |
| --- | --- | --- |
| Promessa com número grande de clientes ou pacientes | 7 | Não ter número ainda é aceitável; não inventar. Quando houver, número com origem e data. |
| "Melhor" ou "número um" no título | 2 (odontologia) | Proibido no RXSync (regra 22). |
| Preço visível na tabela de planos da página inicial | 2 (iClinic, Amigo; a Clinicorp cita preço só nas perguntas) | O RXSync já mostra; manter. É diferencial e cumpre o Decreto 7.962. |
| Teste grátis sem cartão | 3 (iClinic, Simples Dental, Kommo) | O RXSync já tem 7 dias sem cartão; manter como a chamada única. |
| Demonstração com pessoa como chamada principal | 4 | O RXSync deixa como link secundário; manter. |
| Depoimento de médico com resultado em porcentagem | 3 | Evitar (CFM e regra 22). DEC-167: secretária ou gestora, sobre agenda e tempo, sem resultado. |
| Imagem da agenda do dia como prova do produto | 3 | O RXSync mostra a conversa no topo e o print de Resultados; considerar Hoje ou a Agenda (pergunta 5.3). |
| Custo extra escrito perto do preço | 3 (iClinic, Ninsaúde, Amigo) | Manter a Implantação completa escrita junto dos planos. |
| Passagem para a pessoa da equipe dita na promessa | 2 | Já está na faixa de confiança; subir para a primeira tela é opção. |

O que nenhum dos 8 mostrou: o painel **por dentro no celular** como prova. O RXSync tem a página
`/painel-da-clinica/` com 9 prints em moldura de celular; isso é raro e vale manter.

### Fontes da seção 1

| Fonte | Endereço | Data |
| --- | --- | --- |
| Doctoralia Pro, página inicial | https://pro.doctoralia.com.br/ | [sem data], acesso 02/12/2026 |
| iClinic, página inicial | https://iclinic.com.br/ | [sem data], acesso 02/12/2026 |
| Feegow, página inicial (erro 503) | https://feegow.com.br/ | não abriu em 02/12/2026 |
| Medicina S/A, "Feegow Clinic: gestão integrada" | https://medicinasa.com.br/feegow-clinic-gestao-integrada/ | [sem data], acesso 02/12/2026 |
| Blip Store, "Feegow: Appointment reminders" | https://store.blip.ai/en/extensions/hy5w7sx | [sem data], acesso 02/12/2026 |
| Startups, "Doctoralia compra brasileira Feegow" | https://startups.com.br/noticias/doctoralia-compra-brasileira-feegow-e-mira-gestao-para-clinicas | [sem data], acesso 02/12/2026 |
| Amigo Tech, página inicial | https://amigotech.com.br/ | [sem data], acesso 02/12/2026 |
| Ninsaúde, página inicial | https://www.ninsaude.com/ | [sem data], acesso 02/12/2026 |
| Clinicorp, página inicial | https://www.clinicorp.com/ | [sem data], acesso 02/12/2026 |
| Simples Dental, página inicial | https://www.simplesdental.com/ | [sem data], acesso 02/12/2026 |
| IT Forum, "Dr. IAgenda lança nova plataforma de IA" | https://itforum.com.br/?p=9618632 | 2026 (dia não conferido), acesso 02/12/2026 |
| Reclame Aqui, Dr. IA I Tecnologias Digitais | https://www.reclameaqui.com.br/empresa/dr-ia-i-tecnologias-digitais-ltda/lista-reclamacoes/ | [sem data], acesso 02/12/2026 |
| respond.io, página de saúde | https://respond.io/pt/industry/healthcare | [sem data], acesso 02/12/2026 |
| Kommo, página de saúde | https://www.kommo.com/br/segmentos/saude/ | [sem data], acesso 02/12/2026 |

---

## 2. Referências de design de painel e de SaaS

### 2.1 Navegação por tamanho de tela (Material 3 e Android)

- As classes de largura da Google: **compacta** abaixo de 600 dp (99,96% dos celulares em pé), **média** de 600 a
  839 dp (93,73% dos tablets em pé), **expandida** de 840 a 1199 dp (97,22% dos tablets deitados), **grande** de 1200 a
  1599 e **extragrande** a partir de 1600.
- A regra que acompanha: barra de navegação embaixo na compacta; trilho na média e na expandida; gaveta lateral só nas
  grandes (e a Material 3 Expressive está trocando a gaveta pelo trilho expandido, segundo o sistema SAP Fiori para
  Android).
- A página avisa: a classe é da **janela**, não do aparelho (no iPad, a tela dividida muda a classe).
- **Para o RXSync:** a árvore do painel já é isso (barra embaixo no celular, trilho no iPad em pé, menu lateral no iPad
  deitado). O corte do iPad em pé (820 px) cai na classe média e o iPad deitado (1024 px) na expandida, o que
  confirma os 3 tamanhos de teste do método (390, 820, 1024). Falta testar o iPad em **tela dividida** (metade de
  1024 = cerca de 507 px, classe compacta: tem de virar a barra de baixo).

### 2.2 Apple (iPhone e iPad)

- "Create controls that measure at least 44 points x 44 points", texto de pelo menos 11 pt, e "Users should see
  primary content without zooming or scrolling horizontally" (Design Tips da Apple).
- As páginas das Human Interface Guidelines (Layout, Tab bars) **não abriram como texto** nesta sessão (a página
  carrega por script). O que se sabe de forma segura vem das Design Tips acima. Não cito aqui o número de abas da barra
  da Apple porque não consegui ler a página.
- **Para o RXSync:** o alvo de 44 px do Âncora coincide com a Apple; o corpo de 16 px está acima do mínimo de 11 pt.

### 2.3 GOV.UK Design System (serviço público para leigos)

- **Uma coisa por página** nas perguntas; o botão se chama "Continue" (não "Next") e fica **à esquerda**; toda página
  de pergunta tem um link **"Back" no alto**, porque parte das pessoas não confia no voltar do navegador, e o voltar do
  navegador precisa continuar funcionando.
- Corpo de **19 px** igual no celular e no computador; 16 px para o texto menor; os títulos é que encolhem no celular
  (48 → 32 px).
- **Para o RXSync:** confirma o molde F ("Passo N de M", "‹ Voltar" no alto, "Continuar") e a regra 15. A diferença: o
  GOV.UK usa corpo de 19 px; o Âncora usa 16 px. Para um público mais velho (seção 3), vale considerar 17 ou 18 px no
  site (pergunta 5.3).

### 2.4 Atlassian Design System (produto de trabalho, denso)

- Corpo padrão de **14 px** nos componentes ("Body M"), 16 px para leitura longa, 12 px "com moderação"; peso Regular
  no texto, Medium na maioria dos componentes, Bold com moderação; estilos de número de destaque (28 e 24 px).
- **Para o RXSync:** a escala do Âncora (16/24 corpo, 14/20 secundário, 12/16 pequeno, número de 28/36) é a mesma
  família de valores, um degrau acima no corpo, o que faz sentido para celular e para quem não é técnico. O peso Medium
  em botão e rótulo também bate com o Âncora (500).

### 2.5 Nielsen Norman Group: painéis, navegação no celular, formulários e público mais velho

- **Painéis** (Laubheimer, 2017): painel é para **bater o olho** ("communicating critical information"); comprimento e
  posição (barras, linhas) se leem com precisão; **pizza, rosca e mostradores redondos** devem ser evitados; cor para
  categoria, não para quantidade, e sempre junto de forma ou lugar.
- **Navegação no celular** (Budiu, 2015): barra de abas visível para poucas opções; o menu escondido ("hambúrguer") é o
  menos achado, "out of sight is out of mind"; com mais de 5 itens, fica difícil manter alvos grandes.
- **Formulários** (Whitenton, 2016): **uma coluna**, rótulo em cima do campo no celular, erro com mais de um sinal
  (contorno, texto, peso), guardar o que a pessoa digitou, marcar o opcional.
- **Público mais velho** (Kane, 2019): letra pequena e clara demais é a queixa recorrente; alvos pequenos causam erro;
  formatos rígidos de telefone e data atrapalham; mensagens de erro passam despercebidas; a habilidade de uso cai cerca
  de 0,8% ao ano dos 25 aos 60 anos.
- **Para o RXSync:** as regras 7 (nada semanal em "Mais"), 18 (uma coluna), 23 (barra ou linha, nunca pizza) e o
  "estado com cor, ícone e palavra" já seguem isso. Novo: **aceitar telefone e CPF em qualquer formato** e limpar no
  servidor (a regra de guardar só dígitos já existe; falta dizer que o campo aceita hífen e parêntese sem erro).

### 2.6 Shopify Polaris

- O endereço antigo de visualização de dados (`polaris-react.shopify.com/design/data-visualization`) agora redireciona
  para a documentação nova do Polaris; **não li a página nova**. Fica fora desta pesquisa.

### 2.7 O que vale para um painel no celular e no iPad, usado por quem não é técnico

1. Barra embaixo no celular com 4 ou 5 destinos sempre visíveis; trilho no iPad em pé; lateral no deitado (2.1, 2.5).
2. Tela inicial que responde "está tudo bem e o que faço agora", em barras e números, sem pizza (2.5).
3. "‹ Voltar" no alto de toda tela abaixo do primeiro nível, sem depender do navegador (2.3).
4. Formulário em uma coluna, rótulo em cima, erro com texto e contorno, aceitar formatos variados (2.5).
5. Alvos de 44 px e corpo de 16 px ou mais (2.2, 2.4, 2.5).
6. Testar a janela, não o aparelho: iPad em tela dividida e com o Slide Over (2.1).

### Fontes da seção 2

| Fonte | Endereço | Data |
| --- | --- | --- |
| Android Developers, "Use window size classes" | https://developer.android.com/develop/ui/compose/layouts/adaptive/use-window-size-classes | [sem data], acesso 02/12/2026 |
| Android Developers, "Build adaptive navigation" | https://developer.android.com/develop/adaptive-apps/guides/build-adaptive-navigation | [sem data], acesso 02/12/2026 |
| SAP Fiori para Android, "Navigation rail" (M3) | https://www.sap.com/design-system/fiori-design-android/v26-4/components/m3-standard-components/navigation-rail/usage | [sem data], acesso 02/12/2026 |
| Apple, "UI Design Dos and Don'ts" (Design Tips) | https://developer.apple.com/design/tips/ | [sem data], acesso 02/12/2026 |
| Apple, Human Interface Guidelines, Layout (não abriu como texto) | https://developer.apple.com/design/human-interface-guidelines/layout | [sem data], acesso 02/12/2026 |
| GOV.UK Design System, "Question pages" | https://design-system.service.gov.uk/patterns/question-pages/ | [sem data], acesso 02/12/2026 |
| GOV.UK Design System, "Type scale" | https://design-system.service.gov.uk/styles/type-scale/ | [sem data] (cita o GOV.UK Frontend v6.0.0), acesso 02/12/2026 |
| Atlassian Design, "Typography" | https://atlassian.design/foundations/typography | [sem data] (© 2026), acesso 02/12/2026 |
| NN/g, Laubheimer, "Dashboards: Making Charts and Graphs Easier to Understand" | https://www.nngroup.com/articles/dashboards-preattentive/ | 18/06/2017 |
| NN/g, Budiu, "Basic Patterns for Mobile Navigation" | https://www.nngroup.com/articles/mobile-navigation-patterns/ | 15/11/2015 |
| NN/g, Whitenton, "Website Forms Usability: Top 10 Recommendations" | https://www.nngroup.com/articles/web-form-design/ | 01/05/2016 |
| NN/g, Kane, "Usability for Older Adults: Challenges and Changes" | https://www.nngroup.com/articles/usability-for-senior-citizens/ | 08/09/2019 |

---

## 3. Acessibilidade e leitura

### 3.1 WCAG 2.2 (versão de 12/12/2024)

Os critérios que mais pesam no site e no painel do RXSync:

| Critério | Nível | O que pede | Como o Âncora está |
| --- | --- | --- | --- |
| 1.4.3 Contraste mínimo | AA | texto com 4,5:1 (3:1 para texto grande) | cumpre: texto 17,7:1, texto 2 7,8:1, marca 9,2:1 (`painel-novo.md`, seção 11) |
| 1.4.11 Contraste de não texto | AA | bordas de campo, ícones e foco com 3:1 | borda de campo `#848E93` com 3,4:1: cumpre por pouco; a divisória `#E3E7E8` (1,3:1) só pode ser enfeite, nunca a única pista de um campo |
| 1.4.4 Texto ampliado | AA | 200% sem perder conteúdo | testado (360 px com zoom de 200%) |
| 1.4.10 Refluxo | AA | sem rolar para o lado a 320 px de largura | o painel novo já foi medido sem rolagem a 320 px (mapa do painel, seção 14); **no site, falta testar a 320 px** |
| 2.2.2 Pausar, parar, esconder | A | movimento automático que dura mais de 5 s precisa de pausa | a grade de pontos e a digitação do título do site: conferir se param sozinhas ou se há como pausar |
| 2.3.3 Animação por interação | AAA | dá para desligar a animação disparada por toque | já: "Reduzir movimento" desliga tudo |
| 2.4.7 Foco visível | AA | foco sempre visível | anel de 3 px na marca, afastado 2 px |
| 2.4.11 Foco não escondido | AA (novo na 2.2) | o item com foco não pode ficar todo coberto | atenção ao botão fixo embaixo no celular, à barra de baixo e ao aviso de cookies, que podem cobrir o campo focado |
| 2.5.8 Tamanho do alvo (mínimo) | AA (novo na 2.2) | 24 × 24 px, com exceções | o Âncora usa 44 px, acima do mínimo |
| 2.5.5 Tamanho do alvo (melhorado) | AAA | 44 × 44 px | o Âncora já mira aqui; o W3C recomenda os 44 px para links e controles importantes |
| 3.3.7 Entrada repetida | A (novo na 2.2) | não pedir de novo o que a pessoa já deu no mesmo processo | contratar e onboarding: o "Confira suas respostas" ajuda; conferir que o onboarding não pede de novo o que o contratar já pediu |
| 3.3.8 Autenticação acessível | AA (novo na 2.2) | entrar sem teste de memória ou de cópia; colar e o gerenciador de senha precisam funcionar | conferir a entrada do painel (código por e-mail ou WhatsApp: deixar colar o código e preencher sozinho no celular) |

### 3.2 Regras brasileiras

- **Lei Brasileira de Inclusão (Lei 13.146/2015), art. 63:** "É obrigatória a acessibilidade nos sítios da internet
  mantidos por empresas com sede ou representação comercial no País". Vale para o site e para o painel do RXSync.
- **eMAG 3.1** (governo eletrônico): baseado na WCAG 2.0, obrigatório para sites do governo (Portaria nº 3, de
  07/05/2007). Para uma empresa privada, é referência, não obrigação; a WCAG 2.2 já cobre e passa dele.
- **ABNT NBR 17225:2025** ("Acessibilidade em conteúdo e aplicações web — Requisitos"), 1ª edição de 11/03/2025: a
  primeira norma brasileira de acessibilidade web, alinhada à WCAG 2.2, com 146 diretrizes; a consulta é gratuita no
  site da ABNT, segundo as notícias. **Não li o texto da norma**; fica como referência para o Jean decidir se o RXSync
  declara conformidade com ela (pergunta 5.3).

### 3.3 Letra e leitura para público mais velho

- Médicos donos de consultório e secretárias com mais tempo de casa são parte do público. A NN/g (2.5) mostra que
  letra pequena e clara demais é a queixa mais repetida, e que a habilidade de uso cai desde os 25 anos.
- O GOV.UK usa 19 px no corpo para todo mundo; a Apple pede no mínimo 11 pt; a Atlassian usa 14 px em produto denso.
  O Âncora fica no meio: 16 px no corpo, 14 px no secundário, nada abaixo de 12 px.
- Linha de até cerca de 70 caracteres (já no Âncora), contraste alto no texto secundário (o Âncora usa 7,8:1, bem
  acima do mínimo, o que é bom para quem enxerga menos).

### 3.4 Números tabulares

- A Inter tem algarismos de largura fixa (`tnum`): "Fixed-width numbers are useful for tabular data, where comparing
  columns across rows is desired" (página da Inter). O Âncora já liga os números tabulares na página inteira e o
  `verificar_site.mjs` confere. Nada a mudar; só lembrar de manter em horários, preços e indicadores do site também.

### Fontes da seção 3

| Fonte | Endereço | Data |
| --- | --- | --- |
| W3C, Web Content Accessibility Guidelines (WCAG) 2.2 | https://www.w3.org/TR/WCAG22/ | 12/12/2024 (versão REC) |
| W3C, Understanding SC 2.5.8 Target Size (Minimum) | https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html | [sem data], acesso 02/12/2026 |
| Lei 13.146/2015 (Lei Brasileira de Inclusão), art. 63 | https://www.planalto.gov.br/ccivil_03/_ato2015-2018/2015/lei/l13146.htm | 06/07/2015 |
| Governo Digital, "Modelo de Acessibilidade" (eMAG 3.1) | https://www.gov.br/governodigital/pt-br/acessibilidade-e-usuario/acessibilidade-digital/modelo-de-acessibilidade | [sem data], acesso 02/12/2026 |
| eMAG, site oficial | https://emag.governoeletronico.gov.br/ | [sem data], acesso 02/12/2026 |
| Teletime, "ABNT lança norma para aprimorar a acessibilidade de sites" | https://teletime.com.br/11/03/2025/abnt-lanca-norma-para-aprimorar-a-acessibilidade-de-sites/ | 11/03/2025 |
| Câmara dos Deputados, ABNT NBR 17225 (PDF) | https://www2.camara.leg.br/a-camara/estruturaadm/gestao-na-camara-dos-deputados/responsabilidade-social-e-ambiental/acessibilidade/pdfs/ABNTNBR17225AcessibilidadeDigitalparaWeb.pdf | 11/03/2025 (edição), não lido |
| Inter (Rasmus Andersson), página da fonte | https://rsms.me/inter/ | [sem data], acesso 02/12/2026 |
| NN/g, Kane, "Usability for Older Adults" | https://www.nngroup.com/articles/usability-for-senior-citizens/ | 08/09/2019 |

---

## 4. Regras do setor

### 4.1 CFM: publicidade médica (Resolução CFM nº 2.336/2023)

- **Existe e está em vigor.** Resolução CFM nº 2.336/2023, publicada no DOU em 13/09/2023; entrou em vigor 180 dias
  depois (art. 17), em março de 2024, revogando a 1.974/2011. Não achei nenhuma resolução de 2025 ou 2026 que a altere
  (a 2.463/2026 mexe em outra, a 2.386/2024, sobre conflito de interesse de entidades médicas).
- **A quem vale:** aos médicos e, "naquilo que couber", às pessoas jurídicas de natureza médica (art. 11). O RXSync é
  empresa de software, não de natureza médica: o site do RXSync **não** é publicidade médica. Mas o cliente do RXSync é
  médico, e ele responde pelo que divulga e pelo que endossa.
- **O que importa para o site do RXSync:**
  - art. 11, IV: é vedado ao médico "participar de propaganda/publicidade de [...] quaisquer outros produtos,
    induzindo à garantia de resultados". **Depoimento de médico no site do RXSync é o médico participando de
    publicidade de um produto.** Se o depoimento falar de resultado ("aumentou X%"), quem corre o risco ético é o
    médico. Isso reforça a DEC-167 (depoimento sóbrio, sobre agenda e tempo da equipe, primeiro de secretária ou
    gestora).
  - art. 11, XII e § 2º, f: "garantir, prometer ou insinuar bons resultados" e usar "representações visuais [...] que
    induzam à percepção de garantia de resultados". A calculadora "Quanto custa deixar mensagem sem resposta?" mostra
    uma estimativa: precisa dizer que é estimativa e de onde vem cada número.
  - art. 11, XIII: listas do tipo "melhor médico". Não se aplica ao RXSync, mas explica por que "melhor" soa mal para
    esse público.
  - art. 14, II, g: depoimentos "devem ser sóbrios, sem adjetivos que denotem superioridade ou induzam a promessa de
    resultado".

### 4.2 CFM: inteligência artificial (Resolução CFM nº 2.454/2026)

- **Existe e está em vigor.** Resolução CFM nº 2.454, de 11/02/2026, publicada no DOU em 27/02/2026 (retificação em
  05/03/2026); vigor 180 dias depois da publicação (art. 23). O CFM anunciou a entrada em vigor em 26/08/2026.
- **O que diz que toca o RXSync:**
  - Anexo II, I: soluções de **baixo risco** atuam "em funções administrativas, operacionais ou de apoio de baixo
    impacto. Exemplos: sistemas de IA para agendamento de consultas, [...] chatbots fornecendo informações gerais de
    saúde (sem personalizar aconselhamento clínico)". A assistente do RXSync, que agenda e responde o administrativo,
    cabe aqui.
  - art. 13: a categoria de risco "deverá ser informada ao usuário", e "usuário externo" inclui o paciente (Anexo I,
    VIII).
  - art. 5º, § 1º: o paciente tem direito de ser informado quando a IA for "apoio relevante em seu cuidado, diagnóstico
    ou tratamento"; § 2º: é vedado delegar à IA a comunicação de diagnóstico, prognóstico ou decisão terapêutica.
  - art. 7º, § 3º: IA com "finalidade mercantil, publicitária ou promocional deve observar rigorosamente as normas
    éticas relativas à publicidade médica" (volta à 2.336).
  - Anexo III, I: transparência sobre o funcionamento, as finalidades, os dados usados e a supervisão, "em linguagem
    clara".
- **Conferência do texto atual do site:** o card "Pronta para a Resolução CFM nº 2.454/2026" diz que ela "pede que o
  paciente saiba que não fala com uma pessoa". O texto da resolução pede que a **categoria de risco** seja informada ao
  usuário (art. 13) e que o paciente seja informado quando a IA for apoio relevante no cuidado (art. 5º, § 1º); não
  achei uma frase que diga exatamente "não fala com uma pessoa". A prática do RXSync (se apresentar como atendimento
  automatizado) cumpre o espírito, mas a frase do site atribui à resolução algo que ela não diz com essas palavras. E
  "Pronta para" pode ser lida como selo. Ver pergunta 5.3.
- **A resolução vale para o médico e para a instituição de saúde, não para o fornecedor de software.** O site pode
  dizer o que a assistente faz para ajudar o médico a cumprir; não pode dizer que o RXSync é "aprovado" ou "certificado"
  pelo CFM (o método já proíbe "aprovado pelo CFM").

### 4.3 CDC e Decreto 7.962/2013 (venda pela internet)

- **Decreto 7.962/2013, art. 2º:** o site que vende precisa mostrar, "em local de destaque e de fácil visualização":
  nome empresarial e CNPJ; endereço físico e eletrônico; características essenciais do serviço; o preço com as
  **despesas adicionais discriminadas**; as condições integrais da oferta (pagamento, prazo); e as **restrições** de
  forma clara e ostensiva.
- **art. 4º:** sumário do contrato **antes** de contratar, com destaque para as cláusulas que limitam direitos; meio de
  corrigir erros antes de finalizar; confirmação imediata; contrato para guardar; atendimento eletrônico para dúvida,
  reclamação, suspensão ou **cancelamento**, com resposta em até 5 dias.
- **art. 5º:** dizer de forma clara e ostensiva como exercer o **arrependimento**, pela mesma ferramenta da compra, com
  confirmação imediata. (O direito de 7 dias é o do art. 49 do CDC; se ele vale para clínica que contrata software para
  o próprio negócio é questão jurídica, tarefa do Jean.)
- **Como o RXSync está:** o rodapé já tem a razão social e o CNPJ; os preços estão na página; a Implantação completa
  está junto dos planos; o contratar tem "Confira suas respostas" com "Alterar". **Faltam conferir:** o endereço físico
  no rodapé; um **sumário do contrato** no passo final do contratar (as 3 ou 4 cláusulas que limitam direitos, em
  linguagem simples, com o link dos Termos); e o caminho de cancelar e de se arrepender escrito no site, não só no
  painel.

### 4.4 LGPD e cookies

- **Guia da ANPD "Cookies e Proteção de Dados Pessoais"** (18/10/2022; documento orientativo, não norma), segundo os
  comentários de escritórios e o ofício da própria ANPD: cookies que dependem de consentimento ficam **desligados por
  padrão**; o botão de **rejeitar** precisa ser fácil de ver, no primeiro e no segundo nível; é má prática dar destaque
  só ao "Aceitar"; o banner tem duas camadas (a escolha rápida e o detalhe). Não consegui ler o PDF do guia: o endereço
  da ANPD que a busca deu é o do processo, e o espelho da Unioeste não abriu nesta sessão.
- **Como o RXSync está:** o Google Analytics só carrega depois de "Aceitar" e o chat só no toque (DEC-112). Conferir na
  prancheta: o "Só os necessários" (o botão de recusar de hoje) com o **mesmo peso visual** do "Aceitar" (dois botões iguais, nenhum na cor da marca, ou os
  dois), e o aviso sem cobrir o campo com foco (WCAG 2.4.11).

### 4.5 O que isso muda no texto e no desenho do site

1. Nada de "melhor", "garante", "100%", "aprovado" ou "certificado pelo CFM"; nenhum número de resultado.
2. Depoimento só sóbrio, sem resultado, de preferência de secretária ou gestora; se for de médico, sem adjetivo de
   superioridade e sem número.
3. A calculadora mostra que é estimativa e a origem de cada número, ao lado do resultado, não em nota escondida.
4. Preço, implantação, o que não está incluído e as restrições ficam perto do preço, no mesmo tamanho de letra.
5. Antes de pagar: sumário do contrato em linguagem simples; depois de pagar: confirmação e o contrato para guardar.
6. Cancelar e arrepender: o caminho escrito no site, nas Dúvidas, e no painel (Conta).
7. Cookies: "Só os necessários" (o recusar de hoje) tão visível quanto "Aceitar".
8. IA: dizer o que ela faz (administrativo), o que não faz (diagnóstico, orientação clínica) e a categoria de risco,
   com o número e a data da resolução, sem dizer que a resolução "aprova" o produto.

### Fontes da seção 4

| Fonte | Endereço | Data |
| --- | --- | --- |
| Resolução CFM nº 2.336/2023 (PDF oficial) | https://sistemas.cfm.org.br/normas/arquivos/resolucoes/BR/2023/2336_2023.pdf | publicada no DOU em 13/09/2023 |
| CFM, "CFM atualiza resolução da publicidade médica" | https://portal.cfm.org.br/noticias/cfm-atualiza-resolucao-da-publicidade-medica | 12/09/2023 |
| Resolução CFM nº 2.454/2026 (PDF oficial) | https://sistemas.cfm.org.br/normas/arquivos/resolucoes/BR/2026/2454_2026.pdf | 11/02/2026; DOU 27/02/2026; retificação 05/03/2026 |
| CFM, "Regras sobre uso da IA na medicina entram em vigor no dia 26 de agosto" | https://portal.cfm.org.br/noticias/regras-sobre-uso-da-ia-na-medicina-entram-em-vigor-no-dia-26-de-agosto | 26/08/2026 |
| Resolução CFM nº 2.463/2026 (outro assunto, conferida) | https://sistemas.cfm.org.br/normas/arquivos/resolucoes/BR/2026/2463_2026.pdf | 2026 (não lida por inteiro) |
| Decreto nº 7.962/2013 | https://www.planalto.gov.br/ccivil_03/_ato2011-2014/2013/decreto/d7962.htm | 15/03/2013 |
| Lei nº 8.078/1990 (CDC), arts. 37 e 49 | https://www.planalto.gov.br/ccivil_03/leis/l8078compilado.htm | 11/09/1990 (não reaberta nesta sessão) |
| ANPD, ofício com as recomendações de cookies | https://www.gov.br/anpd/pt-br/assuntos/noticias/sei_pr-3368186-oficio.pdf | [sem data], visto na busca |
| Migalhas, "As orientações da ANPD para o uso de cookies" | https://www.migalhas.com.br/depeso/376525/as-orientacoes-da-anpd-para-o-uso-de-cookies | 04/11/2022 |
| Lefosse, "ANPD publica guia orientativo sobre o uso de cookies" | https://lefosse.com/noticias/anpd-publica-guia-orientativo-sobre-o-uso-de-cookies | [sem data], visto na busca |

---

## 5. Conclusões para o RXSync

### 5.1 O que manter do Âncora

1. **Branco predominante e a marca só no que se toca** (botão principal, link, foco, selecionado). Nenhum dos 8
   concorrentes abertos tem uma regra tão clara, e ela é a que deixa o estado (verde, atenção, erro) legível.
2. **Os tokens como fonte única** e o `verificar_site.mjs` travando cor e tamanho fora deles. É o que o ADR 0004 pede
   para gastar pouco a cada ajuste.
3. **Alvos de 44 px e 48 no principal**, acima do mínimo da WCAG 2.2 (24 px) e igual à Apple.
4. **Corpo de 16 px, nada abaixo de 12, pesos até 600, números tabulares.**
5. **Barra embaixo no celular, trilho no iPad em pé, lateral no deitado**, igual ao Material 3 e à Central.
6. **Hoje como "o que precisa de mim" antes dos números**, barras e linhas, nunca pizza (NN/g).
7. **Molde F com "‹ Voltar", "Passo N de M" e "Confira suas respostas"** (GOV.UK).
8. **Preço visível no site e teste grátis sem cartão como chamada única.** Só 2 dos 8 concorrentes abertos mostram preço.
9. **Escuro só pela escolha da pessoa**; "Reduzir movimento" desliga tudo.
10. **A linguagem do CFM** e a DEC-167 para depoimentos: o mercado faz o contrário (resultado em %, "melhor") e é
    justamente o que o médico não pode endossar.

### 5.2 O que mudar (ou conferir) no redesenho

1. **Testar o site a 320 px** (o número da WCAG 1.4.10), além de 360, 390, 820 e 1024 (o painel já passa a 320 px).
2. **Testar o iPad em tela dividida** (cerca de 507 px, deve virar a barra de baixo) e com o teclado aberto.
3. **Foco não escondido (2.4.11):** conferir botão fixo embaixo, barra de baixo e aviso de cookies sobre o campo focado.
4. **Movimento automático do topo do site** (digitação e grade de pontos): se durar mais de 5 s, precisa de pausa
   (2.2.2); proposta: parar sozinho depois de uma volta.
5. **Entrada do painel (3.3.8):** deixar colar o código e preencher sozinho no celular.
6. **Campos de telefone, CPF e data aceitam qualquer formato** (com hífen, ponto, parêntese) e limpam no servidor.
7. **Sumário do contrato** no último passo do contratar (Decreto 7.962, art. 4º, I) e o caminho de cancelar e de se
   arrepender escrito no site.
8. **Endereço físico no rodapé** (Decreto 7.962, art. 2º, II): já decidido. O rodapé mostra a cidade da sede
   ("Florianópolis/SC"), sem rua nem número, como risco aceito pelo Jean (DEC-111; mapa do site, ponto 3). Nada muda
   no redesenho sem uma decisão nova dele.
9. **Aviso de cookies com o "Só os necessários" do mesmo peso que o "Aceitar".**
10. **Card do CFM no site:** trocar "Pronta para a Resolução" e "pede que o paciente saiba que não fala com uma pessoa"
    por uma frase que cite o que o texto diz (baixo risco, Anexo II; categoria informada ao usuário, art. 13).
11. **A calculadora:** a palavra "estimativa" e a origem dos números ao lado do resultado.
12. **Prova sem números inventados:** enquanto não houver depoimento real, a prova do site é o próprio produto (o teste
    da assistente, os prints do painel por dentro, a passagem para a equipe). Quando houver número, com origem e
    período (como faz o Simples Dental com o Reclame Aqui).
13. **A borda de campo `#848E93` (3,4:1)** está a 0,4 do mínimo da WCAG 1.4.11; conferir no fundo 2 (`#F7F8F8`), onde
    o contraste cai.

### 5.3 Perguntas para o Jean (respondidas: DEC-240 e DEC-241)

O Jean aprovou todas as sugestões em 02/12/2026 (DEC-240; o card do CFM, DEC-241, saiu já). A 6 e a 7 viraram tarefas
jurídicas dele na #167. O texto abaixo fica como registro.

1. **Corpo do site em 16 ou 18 px?** O GOV.UK usa 19 px para todos; o painel precisa de densidade. *Sugestão:* 18 px
   só no texto corrido do site, 16 px no painel; vira um token novo (`--t-corpo-site`).
2. **Qual tela do painel aparece no site como prova principal?** Hoje é a tela Resultados. Três concorrentes mostram a
   agenda do dia. *Sugestão:* a tela Hoje no celular (responde "o que eu faço agora"), com Resultados como segunda.
3. **O RXSync declara conformidade com a ABNT NBR 17225:2025 ou com a WCAG 2.2 AA?** *Sugestão:* declarar "segue a
   WCAG 2.2, nível AA" numa página de acessibilidade, só depois dos testes automáticos e de uma conferência manual;
   a NBR fica para quando o texto for lido por inteiro.
4. **O card do CFM no site.** *Sugestão:* "A Resolução CFM nº 2.454/2026 classifica a IA de agendamento como de baixo
   risco (Anexo II). A assistente se apresenta como atendimento automatizado e cuida só do administrativo." Sem
   "Pronta para".
5. **Depoimentos de médicos.** *Sugestão:* manter a DEC-167 e, quando houver depoimento de médico, uma frase sem número
   e sem adjetivo, com a autorização por escrito guardada; nunca resultado de faturamento.
6. **Sumário do contrato no contratar:** quais cláusulas entram? *Sugestão:* prazo e cancelamento, cobrança da
   Implantação completa, limite de mensagens e o que a assistente não faz; tarefa jurídica do Jean.
7. **O direito de arrependimento de 7 dias vale para clínica (pessoa jurídica que contrata para o negócio)?**
   *Sugestão:* tarefa jurídica do Jean; até lá, escrever no site como cancelar, sem prometer o arrependimento.
8. **A animação do topo do site fica?** *Sugestão:* manter, mas parar sozinha depois de uma volta (WCAG 2.2.2).
9. ~~**Endereço físico no rodapé**~~: já decidido pela DEC-111 (a cidade da sede, sem rua nem número, risco aceito).
   Fica como está.

### 5.4 O que fica para as pranchetas em HTML (depois da Fase 4)

Pelo ADR 0004, uma prancheta por seção, com todas as telas e estados lado a lado:

1. **Prancheta de tokens e componentes** primeiro (o que muda das seções 5.2 e 5.3: corpo do site, cookies, campo de
   formatos livres), antes de qualquer tela.
2. **Site, página inicial:** a ordem da P7 com a prova escolhida (5.3, item 2), o card do CFM novo, a calculadora com a
   estimativa, a animação que para.
3. **Site, contratar:** o sumário do contrato no último passo e a confirmação.
4. **Painel, Hoje e a casca** (barra, trilho, lateral), a 320, 390, 507 (tela dividida), 820 e 1024 px, claro e escuro.
5. **Painel, entrada** (código que cola e preenche sozinho).
6. **Painel, Agenda e Pacientes** (molde B e C), **Assistente e Conta** (D e E), com o caminho de cancelar visível.
7. **E-mails** na moldura da P12.
8. **Central:** fora do redesenho público, mas qualquer mudança de token ou componente desta lista vale para ela também
   (mesmo `tokens.css`, mesmas 23 regras do método); a árvore da DEC-191 não muda.

Rodada final de cada prancheta: capturas em 390 e 820 px, claro e escuro, todos os estados; durante as rodadas, só o
que mudou, em 390 px e claro.

### Fontes da seção 5

As das seções 1 a 4 e os arquivos do repositório citados na seção 0. Nenhuma fonte nova.

---

## Questões abertas para o Jean

Nenhuma. As perguntas da seção 5.3 (**Q-RD-1 a Q-RD-8**) foram respondidas pelo Jean em 02/12/2026: Q-RD-1 a Q-RD-8 →
DEC-240 (a Q-RD-4 aplicada pela DEC-241; a Q-RD-6 e a Q-RD-7 viraram tarefas jurídicas do Jean na #167 e foram respondidas na DEC-302). A 9 já tinha
resposta (DEC-111).
