# Leads na Central: o fluxo, o encaixe e a prancheta

<!-- caminhos-antigos: começo (documento de trabalho: cita os caminhos da proposta, que só existem depois do código; DEC-208) -->

**O que vem depois:** o CRM dos leads ([leads-crm.md](leads-crm.md), DEC-458 a DEC-460) toma o lugar deste desenho quando o
código dele sair.

**O que é:** o desenho da visão de leads da Central RXSync, pedida pelo Jean em 04/12/2026 (DEC-261, "lead novo nunca
mais fica sem resposta"). O caminho é o do ADR 0004 do documento Padrões da operação e do [método](metodo.md): o fluxo e o encaixe
(este documento), depois a prancheta em HTML e, só com o ok do Jean, o código. É para o Jean (que aprova pelas fotos) e
para a sessão que vai escrever o código.

**Estado:** o fluxo, o encaixe e a prancheta saíram e o Jean aprovou todas as sugestões em 05/12/2026 (DEC-264, seção
6), e o código saiu com a DEC-267 (`sql/124`, o 04 e a seção Leads da Central), com o teto (saiu na DEC-520) de 30 e-mails de lead por
dia ao Jean. O `lead.atualizado` da Maria (Q-LD-2): o lado da RXSync saiu com a DEC-341 (o workflow 48 e o `sql/182`) e ligou com o `sql/185`; o envio da Maria saiu no marialuisa-sistema#223 e liga pelo "liga rxsync.lead" do Jean. O e-mail ao Jean a
cada lead novo (o 20, o 40 e o 41) e o lead novo sempre à Maria com a chave dela (`sql/123`) já saíram com a DEC-261;
esta visão não muda nenhum dos dois.

**A prancheta** (saiu do repositório do site quando o código ficou pronto): `_pranchetas/leads.html` no `rxsync-website` (a pasta começa com "_", então o GitHub Pages não a publica),
com o estilo da própria Central (`central/fonte/estilo.css` e o `tokens.css`): nenhuma cor, tamanho ou componente novo.
As fotos são feitas pelo `scripts/fotos/prancheta_fotos.mjs` de lá e estão em [`fotos/leads/`](fotos/leads/). Os nomes, as
clínicas e os telefones são inventados.

## 1. O que está fora do lugar hoje

| # | Onde | O que fere | Regra |
| --- | --- | --- | --- |
| L-1 | Central › Crescimento | Os pedidos de demonstração, os testes ao vivo e os cadastros parados ficam em três listas separadas, numa tela de **Análise**, junto com os gráficos. Lead é coisa de **ação**, não de análise: os dois pedidos de 13/11 e 03/12 ficaram semanas sem contato. | o que precisa de ação antes da informação; o lugar natural |
| L-2 | Central › Hoje | O "Precisa da sua atenção" só mostra "N pedidos de demonstração" como **informação** (a cor mais fraca, que não conta no número da seção), e nada do teste ao vivo nem do cadastro parado. | molde A ("Precisa de você"); um aviso por vez |
| L-3 | Crescimento | Os cadastros parados só aparecem no período de 90 dias (com a chave do funil completo), e só depois de 14 dias parados. Um cadastro que parou hoje não aparece em lugar nenhum. | nada usado toda semana escondido |
| L-4 | Crescimento | A mesma pessoa que fez o teste ao vivo e depois pediu a demonstração aparece duas vezes, em listas diferentes, sem ligação. | um jeito só |
| L-5 | Crescimento | Não há como dizer "já respondi": a lista não tem estado, e quem já foi atendido continua igual a quem não foi. | estado sempre com cor, ícone e palavra |
| L-6 | — | Não se vê o que a Maria já fez com o lead (avisada, entregue, erro), nem quando ela ligar. | — |

## 2. O fluxo (quem, o quê, em que ordem, onde)

**Quem usa:** o Jean, pelo celular ou pelo iPad, quase sempre a partir do e-mail do lead novo (DEC-261) ou do Hoje. Depois
que a Maria ligar, ela age primeiro, e o Jean confere e entra quando ela chamar.

**O que ele precisa resolver, nesta ordem:**
1. saber que há lead sem resposta (o e-mail na hora; o Hoje e o número na seção, ao abrir a Central);
2. ver quem é, de onde veio e o que pediu, num lugar só, sem abrir três listas;
3. falar com a pessoa (WhatsApp ou e-mail) e dizer à Central que respondeu;
4. ver o que a Maria já fez com cada um;
5. de vez em quando, olhar os encerrados (virou cliente, pediu para parar, sem retorno).

```mermaid
flowchart TD
  E[E-mail do lead novo<br/>DEC-261] -->|link| L1
  H[Hoje: Precisa da sua atenção<br/>'N leads sem resposta'] -->|1 toque| L
  M[Menu: Operação › Leads] -->|1 toque| L
  L[Leads: Sem resposta] -->|1 toque no lead| L1[O lead: quem, origem,<br/>o que pediu, a linha do tempo]
  L -->|ação rápida| W[WhatsApp]
  L -->|ação rápida| R["Já respondi"]
  L1 --> W
  L1 --> EM[E-mail]
  L1 --> R
  R --> A[Em conversa]
  L1 -->|cadastro| F[A ficha da clínica<br/>Clientes › ficha]
  A -->|"Encerrar o lead"| X[Encerrados: virou cliente,<br/>não quis, sem retorno]
  MA[Maria: evento entregue,<br/>erro ou parou] -.->|linha do tempo| L1
```

**Toques:** do e-mail ao lead, 1 (o link abre o lead; se a sessão tiver caído, a entrada leva de volta a ele). Do Hoje
ao lead, 2. Do lead ao WhatsApp, 1. Marcar "Já respondi", 1, sem confirmação (nível 0, com "Desfazer"), porque é
reversível e não apaga nada.

**O que é um lead** (um por pessoa, juntado pelo telefone ou pelo e-mail, Q-LD-4):
- o **pedido de demonstração** (`pedidos_demonstracao`, 180 dias);
- o **teste ao vivo** (`mini_teste`, 90 dias);
- o **cadastro começado** que não aceitou os Termos (`cadastro` "Lead sem aceite", até 12 meses parado, DEC-259); o que
  aceitou vira cliente e sai dos leads, porque já tem ficha e dono no Hoje.

**Os estados** (cada um com cor, ícone e palavra):
- **Sem resposta:** ninguém respondeu ainda. Depois de 24 horas, sobe para **atenção** no Hoje (o número da seção conta);
- **Em conversa:** o Jean marcou "Já respondi", ou a Maria escreveu, a pessoa respondeu, pediu o link ou criou a conta
  de teste (o `lead.atualizado`, DEC-341);
- **Encerrado:** virou cliente (sozinho, quando o mesmo telefone ou e-mail aceita os Termos), não quis, pediu para parar
  (`pessoa.saiu` da Maria, ou o Jean) ou sem retorno (o Jean).

**O que a Maria fez** (a linha do tempo do lead): "Avisada" (o evento entrou na fila), "Recebeu" (2xx), "Não recebeu"
(erro ou desistência, com o tipo), e, quando ela devolver, "Escreveu", "Respondeu", "Marcou conversa com o Jean",
"Pediu para parar". Com a DEC-341, a Maria devolve o `lead.atualizado` (workflow 48): "A Maria abriu a conversa",
"Respondeu à Maria", "Pediu o link à Maria", "Criou a conta de teste" e "Disse à Maria que não quer" (este encerra como
"Não quis"), cada um com a hora e sem nada da conversa; o "Pediu para a Maria parar" vem do `pessoa.saiu` (46). O mais
novo aparece também no item da lista e no alto do lead (0 toque a mais: está onde o Jean já olha).

**Sem internet ou com a Central fora:** o e-mail ao Jean continua sendo a garantia; a visão é o lugar de trabalhar e
de conferir, não o único aviso.

## 3. O encaixe

- **Seção nova "Leads" no grupo Operação**, entre Clientes e Financeiro (lead é ação do dia, como as clínicas). Rota
  `#leads`, com as visões `#leads` (Sem resposta), `#leads/conversa` e `#leads/encerrados`, e o lead em `#leads/<id>`.
  Chave da tela: `tela_leads` (nasce ligada, como as outras telas de leitura).
- **Na barra do celular e no trilho do iPad**, entre Clientes e Avisos (Q-LD-5): é usada todo dia, então não fica em
  "Mais". O número na seção é o de leads sem resposta.
- **Molde B (lista com filtro):** as três visões são **visões do mesmo conteúdo** (os leads), então podem ser filtros; a
  lista mostra o nome (ou a clínica), o tipo e a idade ("há 3 horas"), a origem (a campanha) e o estado; até 3 ações
  rápidas por item: "WhatsApp", "Já respondi" (e, em Encerrados, nenhuma).
- **O lead (molde C, a folha do item):** quem (nome, clínica, WhatsApp, e-mail, a caixa do WhatsApp), de onde veio (a
  página e a campanha), o que pediu (o plano de interesse e o sistema de agenda; a especialidade e quem atende; o plano
  e o ciclo), a linha do tempo (o pedido, o teste, o cadastro, a Maria, as marcas do Jean) e, no fim, "Encerrar o lead" com o
  motivo (nível 1). No cadastro, "Abrir a ficha" leva a Clientes › ficha.
- **Hoje:** "N leads sem resposta" entra em "Precisa da sua atenção" (atenção depois de 24 horas; informação antes),
  com um toque para Leads. Sai a linha "N pedidos de demonstração" (informação), que a de leads cobre.
- **Crescimento:** fica só a análise (os números, os gráficos, por origem e por especialidade); as três listas saem
  dali e passam aos Leads (Q-LD-1).
- **Nomes do dicionário:** "Leads" (a seção), "Sem resposta", "Em conversa", "Encerrados", "Já respondi",
  "Encerrar o lead", "Pedido de demonstração", "Teste ao vivo" (o nome do site para o mini teste), "Cadastro parado".
- **Textos (UX writing):** vazio de "Sem resposta": "Nenhum lead esperando. Os novos chegam também por e-mail."; o
  "Já respondi" volta como "Marcado como em conversa. Desfazer"; o encerrado pela Maria: "Pediu para parar (pela
  Maria). Não escreva de novo."

## 4. O que muda quando o código vier

| Onde | O quê |
| --- | --- |
| SQL (novo) | a tabela `leads_marcas` (o tipo e o código do lead, o estado, o motivo, quando, por quem; 12 meses), a `rx_leads()` (junta os três, pela pessoa, com o estado) e a `rx_central_leads` (a lista, o lead com a linha do tempo da `maria_saida`, o "Já respondi" num toque com desfazer e o encerrar; no código, DEC-267); o `inicio` ganha `leads_sem_resposta` e `leads_24h` |
| Workflow 04 | as ações `leads`, `lead` e `lead_marcar` (e `lead_encerrar`, nível 1) |
| Central (`rxsync-website`) | a seção "Leads" (`03_casca.js`), a tela (`06_telas.js`), o Hoje (`04_hoje.js`) e o Crescimento sem as listas; a lista de caminhos (`painel_alcance.mjs --gravar`) e os testes da Central |
| Mapa | `central.md` (a árvore e as ações), `banco.md` (a tabela e as funções), `funcionalidades.md` |
| Política | nada de dado novo: a marca do Jean é sobre o lead que já está guardado, e some com ele |
| Maria (`marialuisa-sistema`) | só se o Jean disser sim à Q-LD-2: os eventos de volta "o que ela fez" |

**Medição (o que mostra que funcionou):** o tempo até a primeira resposta (mediana) e a parte dos leads respondidos em
24 horas. Os dois números entram em Crescimento. As metas são uma proposta, sem referência pública (Q-LD-6).

## 5. Fotos

Em 390 px (celular) e 1024 px (iPad deitado e computador). As de hoje foram tiradas da Central com o servidor simulado
(`central_simulado.mjs`); as da proposta, da prancheta.

| Tela | 390 px | 1024 px |
| --- | --- | --- |
| Hoje (hoje): os pedidos só como informação | [foto](fotos/leads/antes-hoje-390.webp) | [foto](fotos/leads/antes-hoje-1024.webp) |
| Crescimento › 90 dias (hoje): as três listas separadas | [foto](fotos/leads/antes-crescimento-390.webp) | [foto](fotos/leads/antes-crescimento-1024.webp) |
| D1 · Hoje: os leads sem resposta em "Precisa da sua atenção" | [foto](fotos/leads/d1-390.webp) | [foto](fotos/leads/d1-1024.webp) |
| D2 · Leads › Sem resposta | [foto](fotos/leads/d2-390.webp) | [foto](fotos/leads/d2-1024.webp) |
| D3 · O lead | [foto](fotos/leads/d3-390.webp) | [foto](fotos/leads/d3-1024.webp) |
| D4 · "Já respondi", com Desfazer | [foto](fotos/leads/d4-390.webp) | [foto](fotos/leads/d4-1024.webp) |
| D5 · Leads › Em conversa | [foto](fotos/leads/d5-390.webp) | [foto](fotos/leads/d5-1024.webp) |
| D6 · Leads › Encerrados | [foto](fotos/leads/d6-390.webp) | [foto](fotos/leads/d6-1024.webp) |
| D7 · Nenhum lead esperando | [foto](fotos/leads/d7-390.webp) | [foto](fotos/leads/d7-1024.webp) |
| D8 · Crescimento só com a análise | [foto](fotos/leads/d8-390.webp) | [foto](fotos/leads/d8-1024.webp) |

## 6. Questões respondidas

O Jean aprovou todas as sugestões em 05/12/2026 ([DEC-264](../decisoes.md#dec-264)):

- Q-LD-1 → DEC-264: as listas saem do Crescimento e ficam só em Leads.
- Q-LD-2 → DEC-264: a Maria devolve `lead.atualizado`, com o estado (PR no plano dela; nasce desligado).
- Q-LD-3 → DEC-264: a primeira mensagem da Maria conta como "Em conversa".
- Q-LD-4 → DEC-264: um lead por pessoa (o mesmo telefone ou e-mail).
- Q-LD-5 → DEC-264: Leads na barra do celular e no trilho do iPad, entre Clientes e Avisos.
- Q-LD-6 → DEC-264: as metas da medição, revistas depois de um mês de dados.

## 7. O funil inteiro (DEC-407, `sql/224`)

**O que estava fora do lugar:** a clínica que terminou o cadastro e foi ao ar em teste sumia dos Leads (sem lead antes)
ou ia a Encerrados como "virou cliente"; o Jean não via, numa tela, quem está em cada passo do lead ao pagamento.

**Pesquisa:** os CRMs de SaaS com teste grátis seguem o mesmo caminho (o lead, o teste, a contratação, ganho ou
perdido; HubSpot, Pipedrive e o noCRM.io usam etapas em colunas ou em filtros). O mais simples para o celular é a fila
de etapas com o número de cada uma e a lista da etapa escolhida, como os filtros que a seção já tinha; o quadro em
colunas não cabe em 390 px e pede arrastar, e aqui a etapa vem do que aconteceu, não de um toque.

**O fluxo (quem, o quê, em que ordem, onde, quantos toques):**

```mermaid
flowchart LR
  L[Sem resposta] -->|"Já respondi"| C[Em conversa]
  L -->|criou a conta| T[Em teste]
  C -->|criou a conta| T
  T -->|pagou| P[Contratou]
  L -->|"Encerrar o lead"| E[Encerrados]
  C -->|"Encerrar o lead"| E
  T -->|o teste terminou| E
  P -->|cancelou| E
```

- **Quem:** o Jean, na Central › Leads (Operação), no celular, no iPad e no computador.
- **Os dados:** a `rx_leads_funil` (o servidor, `rx_central_leads`, ação `leads`), uma linha por pessoa ou clínica,
  com a etapa e a situação; lê a `rx_leads` (as fontes e as marcas, como antes) e o `cadastro` (as clínicas que
  aceitaram os Termos). Nada é gravado de novo.
- **A regra das etapas (a mesma da Central):** sem clínica, a etapa é o estado do lead; com a clínica, Em teste é o
  teste grátis em curso (`rx_teste_em_curso`), Contratou é a contratada que não cancelou, e o teste que terminou sem
  contratar e a contratada cancelada vão a Encerrados. A situação no item é a da ficha (`rx_central_situacao`). Ficam
  fora a interna, a marcada como teste e as outras que não contam nos totais (`rx_clinica_nos_totais`).
- **Os toques:** abrir Leads (1) → a etapa (1) → a pessoa (1): o lead, com "Abrir a ficha" quando já é clínica; a
  clínica sem lead ("Conta criada no site") abre direto a ficha. "WhatsApp" e "Já respondi" ficam só em Sem resposta e
  Em conversa.

**O encaixe:** a mesma seção, o mesmo molde (filtros com o número e a lista), as etapas com os nomes do dicionário
("Em teste", a situação "Em teste até dd/mm/aaaa"); a etapa sempre em palavra, além da cor.
