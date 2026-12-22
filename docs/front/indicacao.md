# O programa de indicação: o fluxo, o encaixe, a pesquisa e a prancheta

<!-- caminhos-antigos: começo (documento de trabalho: cita os caminhos da proposta, que só existem depois do código; DEC-208) -->

**O que é:** o desenho do programa de indicação do RXSync, a linha 17c do plano da Maria
(`docs/planos/maria-funcionaria.md` do `marialuisa-sistema`, seção 7.14, DEC-249 de lá). O caminho é o do ADR 0004 do
`saas-standards` e do [método](metodo.md): o fluxo e o encaixe (este documento), a pesquisa, a prancheta em HTML e, só
com o ok do Jean, o código. **Para quem:** o Jean, que aprovou pelas fotos e respondeu as questões da seção 9, e a sessão
que escreve o código. **É dinheiro: alto risco.** Nada aqui muda cobrança, banco ou workflow.

**Estado:** o desenho saiu para o Jean aprovar ([DEC-287](../decisoes.md#dec-287)), e o Jean o **aprovou em
07/12/2026**, com as 19 sugestões da seção 9 aceitas como estão ([DEC-297](../decisoes.md#dec-297)): elas são as regras.
O código vem na ordem da seção 5, tudo desligado pela chave `indicacao_ligada`: **as partes 1, 2 e 3 saíram** (o banco e a
Central, `sql/147` e o 04, DEC-297; os 15% e o mês grátis, `sql/148`, o 30 e o 31, DEC-298; o criar a conta, o pagar,
o painel, o contratar, os Termos v13 e a Política v32, `sql/149`, o 24 e o `rxsync`, DEC-299). **A parte 4 ligou o programa** em [DEC-427](../decisoes.md#dec-427) (`sql/236` e a linha dos
15% no contratar), depois do Asaas em produção e do Anexo V valendo para todos; com ela, a chave para tirar uma clínica do
programa no caso de abuso ([DEC-428](../decisoes.md#dec-428), `sql/237`). **A parte 5 avisa a clínica do mês
ganho por e-mail**, pela RXSync, e não mais pela Maria ([DEC-454](../decisoes.md#dec-454), `sql/255`, seção 2.5).

**A decisão do Jean (seção 7.14 do plano da Maria):** quem indica ganha **1 mês grátis** quando o indicado passa pelo
teste grátis e paga a primeira mensalidade; os meses **acumulam sem limite**. Quem é indicado ganha **15% de desconto
no primeiro mês**. O mês grátis só depois do pagamento confirmado e dos 7 dias para desistir com devolução (a oferta
oficial). O dinheiro só sai das regras gravadas no banco, nunca da conversa da Maria (trava 85 de lá).

**A prancheta:** duas páginas no `rxsync`, `_pranchetas/indicacao-painel.html` (o painel, com o estilo do painel, e o
contratar do site, com as regras da prancheta do cadastro) e `_pranchetas/indicacao-central.html` (a Central, com o
estilo dela). A pasta começa com "_", então o GitHub Pages não a publica. A casca de cada tela (o menu, a barra e o
topo) é a do próprio painel e da própria Central, montada pelo servidor simulado; nenhuma cor, tamanho ou componente
novo. As fotos são do `scripts/prancheta_fotos.mjs` de lá e ficam em [`fotos/indicacao/`](fotos/indicacao/). As
clínicas, os códigos e as datas são inventados; os preços são os oficiais.

## 0. A proposta em 8 linhas

- **Cada clínica pagante tem um código** de 6 letras e números, sorteado no banco, e um link:
  `rxsync.com.br/contratar.html?indicacao=CODIGO`.
- **O indicado cria a conta pelo link** no contratar novo (o D1 do CP-3): o código vai junto no `conta_pedir` do 20 e
  fica no lead; no `conta_confirmar`, nasce a indicação, "Em teste".
- **Os 15%** saem só na primeira mensalidade do indicado: o 30 cria a assinatura como hoje e, logo depois, muda o valor
  da primeira cobrança no Asaas (seção 6). O valor com desconto fica só na `indicacoes`, nunca no `cadastro.asaas_valor`.
- **O mês grátis** nasce 7 dias depois do pagamento confirmado do indicado (Q-IND-2), se ele não desistiu nem foi
  estornado (conferido no Asaas na hora), e é usado pelo 31: a próxima cobrança pendente **da assinatura** de quem indicou
  (nunca uma taxa, nunca de outra clínica do mesmo CNPJ) é removida no Asaas, pela fila `central_pedidos_asaas`. Acumula:
  um mês por cobrança.
- **Autoindicação** (o mesmo CPF ou CNPJ, WhatsApp, e-mail ou cliente do Asaas) não dá nada até o Jean decidir, em
  Financeiro › Indicações ("Vale" ou "Não vale").
- **No painel**, só o dono: "Indicar uma clínica" em Conta, com o link, os meses e cada indicação; o mês grátis aparece
  em Plano e pagamento.
- **Na Central:** "N indicações para conferir" no Hoje, o bloco "Indicações" no Financeiro, a lista e a indicação, e o
  bloco "Indicação" na ficha › Cobrança.
- **A Maria** fica sabendo do mês ganho pela fila `maria_saida`, com `mensagem.pedido` e o modelo `indicacao-mes-ganho`
  (o 44, pela API dela); o código dela nunca entra aqui. Os Termos v13 e a Política seguinte dizem as regras.

## 1. Quem usa e o que precisa resolver

| Quem | O que precisa | Onde é o lugar natural | Frequência |
| --- | --- | --- | --- |
| **A clínica que indica** (o dono) | pegar o link e mandar a um colega; saber se ganhou e quando o mês grátis vale | painel › Conta (é coisa da assinatura) e a mensagem da Maria no WhatsApp | rara (algumas vezes por ano) |
| **O indicado** (dono de outra clínica) | criar a conta e saber que tem 15% | o contratar do site, pelo link | uma vez |
| **O Jean** (Central) | conferir a indicação suspeita; ver quanto foi de desconto e de meses; achar a indicação de uma clínica | Hoje (o que espera ele), Financeiro (o dinheiro), ficha › Cobrança | só quando há alerta; o resumo no Financeiro |
| **A Maria** | avisar a clínica do mês ganho; levar o link no check-in do 30º dia | o WhatsApp dela, pela API | por evento |

**A regra que manda em tudo:** o desconto e o mês só saem do que está gravado no banco (a tabela nova `indicacoes`,
seção 5) e só por workflow do RXSync. Nada vem do navegador, da conversa da Maria nem de pedido por WhatsApp.

## 2. O fluxo (sem visual)

### 2.1 Do link à conta

```mermaid
flowchart TD
  A[a clínica pagante abre Conta › Indicar uma clínica] --> B[toca em Compartilhar o link e manda pelo WhatsApp]
  B --> C[o colega abre rxsync.com.br/contratar.html?indicacao=K7M4PX]
  C --> D[o contratar mostra: chegou por uma indicação, 15% na primeira mensalidade; sem consultar quem indicou]
  D --> E[Criar a conta: o 20 conta_pedir recebe o código junto com o nome, o e-mail e o WhatsApp]
  E --> F{o código existe e é de uma clínica que pode indicar?}
  F -- não --> G[a conta segue igual, sem indicação e sem aviso de erro]
  F -- sim --> H[(o lead guarda o código: cadastro.indicacao_recebida)]
  H --> I[o código do e-mail: conta_confirmar]
  I --> J{o WhatsApp ou o e-mail batem com os de quem indicou?}
  J -- sim --> K[(indicacoes: Para conferir, motivo)]
  J -- não --> L[(indicacoes: Em teste)]
  K --> M[Central: Hoje mostra 1 indicação para conferir]
```

- O código só vale de uma clínica que já pagou a primeira mensalidade, não interna e não cancelada (Q-IND-6). O
  código tem 6 letras e números (Q-IND-17).
- O link não diz quem indicou e o contratar não consulta o código (Q-IND-8): quem tenta códigos ao acaso não descobre
  nada. Código errado não dá erro; a conta nasce sem indicação.
- O lead que já tinha um código: a proposta é ficar com o primeiro (o segundo link não troca), Q-IND-16.
- A conferência usa o CPF ou CNPJ, o WhatsApp, o e-mail e o cliente do Asaas; o IP não é usado, para não guardar dado
  novo (Q-IND-18).

### 2.2 Do teste ao pagamento (os 15%)

```mermaid
flowchart TD
  P[o indicado toca em Escolher o plano, em Conta › Plano e pagamento: CPF ou CNPJ] --> Q{o CPF ou CNPJ bate com o de quem indicou?}
  Q -- sim --> R[(indicacoes: Para conferir)]
  Q -- não --> S[o 30 cria o cliente e a assinatura no Asaas, como hoje]
  S --> T{o cliente do Asaas é o mesmo de quem indicou?}
  T -- sim --> R
  T -- não --> U[o 30 lê a primeira cobrança e muda o valor para 85%: PUT /payments/id]
  U --> V[(indicacoes: valor_primeira, desconto_valor, cobranca_id; o cadastro.asaas_valor fica com o valor cheio)]
  U -- "o Asaas recusou" --> Y[(indicacoes: Para conferir, motivo técnico; a cobrança segue cheia)]
  V --> W[e-mail com o link: primeira mensalidade com 15% de desconto, por indicação]
  R --> X[a cobrança sai cheia; Vale antes do pagamento: o pedido desconto_primeira aplica os 15% na cobrança em aberto]
```

- Os 15% são só sobre a primeira mensalidade, nunca sobre a Implantação completa (que é outra cobrança, `taxa:`).
- No anual à vista, os 15% são de um mês: 15% de 1/12 da anuidade, descontados da primeira anuidade (Q-IND-4).
- **O valor com desconto nunca vai para o `cadastro.asaas_valor`.** O "Decidir" do 31 compara esse campo com o
  `valor_mensal` e, se diferem, pede o `atualizar_valor` (`POST /subscriptions/{id}` com `updatePendingPayments`), que
  desfaria o desconto. O valor esperado da primeira cobrança fica em `indicacoes.valor_primeira`, e o "Entender evento"
  do 30 (a conferência da auditoria #15) lê dali só no primeiro pagamento do indicado com a indicação válida.
- **A troca de plano ou de ciclo antes do primeiro pagamento** (o 24 muda `valor_mensal` e a assinatura): o 31 manda o
  `atualizar_valor` com `updatePendingPayments`, e a primeira cobrança volta ao valor cheio. A proposta: depois do
  `atualizar_valor` de uma clínica com a indicação válida e sem pagamento, o 31 grava de novo o `valor_primeira` (85% do
  novo valor) e pede o `desconto_primeira` outra vez; a conferência de valor do 30 lê sempre a `indicacoes`.
- **O desconto uma vez só:** a assinatura é recriada ao congelar e reativar (`assinatura_recriar`) e ao trocar o ciclo.
  A `rx_indicacao_desconto` recusa quando a indicação já tem `desconto_valor` ou `pago_em`, e esse caso entra no plano de
  testes (seção 5).
- **O valor divergente (`pago_verificar`):** se o indicado paga um valor que não é nem o cheio nem o `valor_primeira`, o
  30 segue o caminho de hoje (aviso ao Jean, sem marcar Pago) e a indicação vai para conferir; ela só passa a "Pagou"
  quando o Jean marcar o pagamento.
- **O "pagar o teste" do painel** (`assinatura_pagar_teste` do 24) e o "Escolher o plano" chamam o `/cobrar-agora` do 30,
  que entra no mesmo "Quem cobrar" (o tipo `teste`); os 15% ficam nesse passo e valem para os dois caminhos e para o
  relógio de 15 minutos.
- **O Asaas avisa o cliente antes do `PUT`:** a cobrança nasce cheia e só depois muda. Na clínica sem `sem_avisos`, o
  e-mail do Asaas da cobrança criada pode chegar com o valor cheio e, depois, o da cobrança alterada. A proposta é
  conferir no sandbox; se acontecer, o e-mail do 30 com o link já diz o valor com desconto.
- **Pix Automático:** a documentação diz que alterar a cobrança cancela a instrução do Pix Automático, e o `DELETE` de
  uma cobrança com autorização ativa não está documentado. O 30 cria hoje com `billingType: UNDEFINED`; se o Pix
  Automático entrar um dia, a indicação passa por um desenho novo (conferência no sandbox, seção 6).

### 2.3 Do pagamento ao mês grátis

```mermaid
flowchart TD
  A[Asaas: PAYMENT_CONFIRMED ou RECEIVED da primeira mensalidade do indicado] --> B[o 30 marca Pago, como hoje]
  B --> C[(indicacoes: Pagou, pago_em, libera_em = pago_em + 7 dias)]
  C --> D[o 31, todo dia às 8h10: as indicações com libera_em até hoje]
  D --> D2[GET /payments/id do pagamento do indicado, na hora]
  D2 --> E{o indicado desistiu ou pediu cancelamento, ou o pagamento tem REFUND_* ou CHARGEBACK_*?}
  E -- sim --> F[(indicacoes: Não valeu, motivo)]
  D2 -- "o Asaas não respondeu" --> D3[tenta na rodada seguinte; 3 dias sem resposta: Para conferir]
  E -- não --> G[(indicacoes: Mês ganho)]
  G --> H[(maria_saida: mensagem.pedido, modelo indicacao-mes-ganho, para quem indicou)]
  G --> I[Central: aviso em Avisos, Financeiro; o resumo do dia conta]
  G --> J[o 31: a próxima cobrança pendente de quem indicou, na foto do Asaas]
  J --> K{há cobrança PENDING da assinatura dela, não taxa, vencendo daqui a 3 dias ou mais?}
  K -- não --> L[espera a próxima rodada: o Asaas gera a cobrança até 40 dias antes]
  K -- sim --> M[(central_pedidos_asaas: indicacao_mes, DELETE /payments/id; a indicação em Usando)]
  M --> M2[o 31, logo antes de executar: GET /payments/id]
  M2 -- "ainda PENDING" --> N[DELETE; deu certo: indicacoes Mês usado, com a cobrança e o vencimento]
  M2 -- "já paga ou mudou" --> L2[o pedido sai como não feito; o mês volta a A usar e pega a seguinte]
  N --> O[deu errado: Para conferir, com a resposta do Asaas; o mês continua ganho]
  H --> P[o 44 manda à Maria; ela avisa a clínica no WhatsApp]
```

- **Só a assinatura de quem indicou:** a cobrança escolhida na foto tem `assinatura = asaas_assinatura_id` da clínica e
  `taxa = false`, como no `sql/113` (a CLI-904). Nunca pelo `asaas_cliente_id`, que é o mesmo para as clínicas do
  mesmo CNPJ (auditoria #15).
- **A foto é diária; a conferência é na hora:** antes de dar o mês, o 31 faz `GET /payments/{id}` do pagamento do
  indicado (o 30 ignora os eventos de estorno, e a foto pode ter um dia); logo antes do `DELETE`, faz `GET` da cobrança a
  remover. Se mesmo assim a clínica pagar a cobrança que foi removida (o boleto ou o Pix já baixados), o pagamento entra
  como "pagamento não identificado" no 30, e a proposta é o Jean lançar esse valor como pagamento antecipado da próxima
  mensalidade, com o mês grátis continuando ganho (Q-IND-15).
- **Um pedido por cobrança:** a `central_pedidos_asaas` não tem índice único hoje. O SQL do código cria o índice único
  parcial (o caminho do `DELETE` com o pedido pendente ou em andamento) e o estado "Usando" na `indicacoes`, para duas
  indicações no mesmo dia nunca pedirem a mesma cobrança.
- **Acumula:** cada mês ganho usa uma cobrança. Com 2 meses a usar, a próxima sai e, no ciclo seguinte, a outra.
- **Anual** (Q-IND-3): à vista, o mês grátis adia a próxima anuidade em 1 mês (`proxima_cobranca` e `mudar_vencimento`,
  que a fila já tem), com a conferência do `sql/113`: se a assinatura já está à frente (a foto tem uma cobrança dela
  depois da data nova), a data não volta e o mês vai para conferir; em 12x, a próxima parcela não sai, como no mensal.
- **Pix combinado fora do Asaas** (DEC-223): não há cobrança para remover; o mês ganho vai para conferir, e o Jean lança
  à mão no combinado.
- **Quem indicou cancelou:** os meses a usar acabam, sem virar dinheiro (Q-IND-9).
- **Desistiu depois dos 7 dias:** o mês já ganho fica (Q-IND-2). Estorno ou chargeback depois do mês lançado: Q-IND-14.
- **"Para conferir" nunca vira "Não valeu" sozinha:** só o Jean decide (Q-IND-1). Uma falha técnica (o `PUT`, o `GET` ou
  o `DELETE` recusados) também vai para conferir e nunca tira o mês de quem indicou nem o desconto do indicado.

### 2.4 Os estados da indicação (cada um com cor, ícone e palavra)

| Estado | Quando | Para a clínica que indicou | Na Central |
| --- | --- | --- | --- |
| **Em teste** | conta criada pelo link | "Em teste" (neutro, informação) | Em andamento |
| **Para conferir** | algo bate com quem indicou, ou o Asaas recusou | não aparece diferente: "Em teste" ou "Aguardando" | Para conferir (atenção, no Hoje) |
| **Pagou** | a primeira mensalidade paga | "Aguardando" (atenção, relógio), com a data do mês | Em andamento: "Mês grátis em 09/12" |
| **Mês ganho** | passaram os 7 dias sem desistência | "Mês ganho" (ok) | Meses ganhos |
| **Usando** | o pedido de remover a cobrança está na fila | "Mês ganho" | Meses ganhos, "na fila do Asaas" |
| **Mês usado** | a cobrança foi removida | "Mês ganho", e o mês em Plano e pagamento | Meses ganhos, com a cobrança |
| **Não valeu** | o teste acabou sem pagar, desistiu nos 7 dias, foi estornado antes do mês, ou o Jean disse "Não vale" (a autoindicação só pela decisão dele) | "Não valeu" (neutro, x), sem dizer o motivo de outra clínica | Não valeram, com o motivo |

### 2.5 O e-mail do mês ganho (DEC-454)

Substitui, nas seções 0 a 5, o aviso pela Maria (`mensagem.pedido`), que fica desligado.

```mermaid
flowchart TD
  A[a indicação ganha o mês] --> B[(indicacao_emails: uma linha por mês ganho)]
  B --> C[o 31, a cada 15 minutos, das 8h às 20h]
  C --> D{estorno, quem indicou cancelada ou fora do programa?}
  D -- sim --> N[nada sai]
  D -- não --> E{como ela paga?}
  E -- por mês ou anual parcelado --> F{a próxima cobrança já saiu do Asaas?}
  F -- não --> G[espera]
  F -- sim --> T1[texto 1: a próxima cobrança não vai sair]
  E -- anual à vista ou Pix combinado --> T2[texto 2: a equipe vai lançar no contrato]
  T1 --> R[Resend, com a chave mes-gratis-ID]
  T2 --> R
  R -- o id do envio --> S[(enviado, uma vez só)]
  R -- falhou --> H[tenta de novo por até 23 horas; depois, aviso à equipe]
```

A clínica não faz nada: zero toques. O e-mail não diz qual clínica foi indicada nem valores.

## 3. O que lê e grava em cada passo

| Passo | Workflow | Lê | Grava | Serviço de fora |
| --- | --- | --- | --- | --- |
| O código da clínica | 30 (ao marcar Pago) ou o SQL do código, para quem já pagou | `cadastro` | `cadastro.indicacao_codigo` (sorteado no banco, `rx_central_sorteio`, único) | — |
| Ver o link e as indicações | 24, ação nova `indicacao_ver` (só o dono, DEC-115) | `cadastro`, `indicacoes` | — | — |
| Criar a conta pelo link | 20, `conta_pedir` (`rx_conta_pedir`, a do `sql/138` copiada com a mudança) | `cadastro` (o código) | `cadastro.indicacao_recebida` no lead | — |
| Confirmar a conta | 20, `conta_confirmar` (`rx_conta_confirmar`) | `cadastro` dos dois, `painel_usuarios` | `indicacoes` (Em teste ou Para conferir) | — |
| O pagar | 24, `assinatura_escolher_plano` (`rx_conta_pagar`, `sql/137`) | o CPF ou CNPJ dos dois | `indicacoes` (Para conferir, se bate) | — |
| Os 15% | 30, "Quem cobrar" (os tipos `contrato` e `teste`, que cobrem o `/cobrar-agora` do 24) e um pedido `desconto_primeira` depois de "Primeira cobrança" | `cadastro`, `indicacoes` (pela função `rx_indicacao_desconto`) | `indicacoes.valor_primeira`, `desconto_valor`, `cobranca_id` (o `cadastro.asaas_valor` fica com o valor cheio) | Asaas, a mudança de valor da cobrança (seção 6) |
| Depois do "Vale" | 04 grava, 31 executa | `indicacoes`, `asaas_fotos` | `central_pedidos_asaas` (`desconto_primeira`) | o mesmo |
| Pago | 30, "Entender evento" (o esperado da `indicacoes`) e "Marcar Pago" | `indicacoes` | `indicacoes` (Pagou, `pago_em`, `libera_em`) | — |
| O mês ganho | 31, todo dia | `indicacoes`, `cadastro` | `indicacoes` (Mês ganho ou Não valeu); `maria_saida` (pelo gatilho); aviso pelo 02 | Asaas `GET /payments/{id}` do pagamento do indicado |
| Usar o mês | 31, a fila | `asaas_fotos` de quem indicou (a assinatura dela, sem taxa) | `central_pedidos_asaas` (`indicacao_mes`); `indicacoes` (Usando, Mês usado) | Asaas `GET` e `DELETE /payments/{id}` (ou o `proxima_cobranca` no anual à vista) |
| Conferir | 04, ações novas `indicacoes`, `indicacao`, `indicacao_marcar` (nível 1, com motivo) | `indicacoes`, `cadastro` | `indicacoes`, `central_registro` | — |
| O aviso da Maria | 44 | `maria_saida` | `maria_saida` (entregue) | a API da Maria (`mensagem.pedido`) |

**A tabela nova `indicacoes`** (um SQL novo, no próximo número livre, no PR do código): `id`, `quem_indicou` e
`indicado` (os `cliente_id`), `codigo`, `estado`, `motivo`, `criada_em`, `valor_primeira`, `pago_em`, `pagamento_id`,
`libera_em`, `mes_ganho_em`,
`mes_usado_em`, `cobranca_removida` (o id do Asaas) e `vencimento_removido`, `desconto_valor`, `conferida_por` e
`conferida_em`. Guardada 5 anos depois do fim do contrato de quem indicou, como o cadastro (Q-IND-12). Colunas novas no
`cadastro`: `indicacao_codigo` e `indicacao_recebida`. A chave nova `indicacao_ligada` na `central_config` (nasce
desligada; sem ela, o link não aparece e o 20 ignora o código).

**A fila `central_pedidos_asaas`** aceita hoje só `GET`, `POST` e `DELETE` (`rx_asaas_pedido_criar`, `sql/029`). Os tipos
novos: `desconto_primeira` (mudar o valor da primeira cobrança do indicado: no 30 logo depois de criar, e depois do
"Vale") e `indicacao_mes` (`DELETE` da cobrança). O `mudar_vencimento` de hoje usa `POST /payments/{id}` só com o `dueDate`
(`sql/100`, `sql/110`), e a documentação descreve o `PUT` com `billingType`, `value` e `dueDate` obrigatórios. A proposta
é o `desconto_primeira` seguir o que funciona hoje (`POST /payments/{id}`), mandando os três campos; os dois jeitos ficam
para conferir no sandbox. Se o `PUT` for o único aceito, a fila passa a aceitar o `PUT` num SQL próprio. Também: o índice
único parcial por caminho para os pedidos pendentes e em andamento.

**A Maria:** o tipo `mensagem.pedido` entra na `maria_eventos` (sql novo) só quando o Jean ligar o touch point
`rxsync.indicacao` do lado dela; os dados do evento são o WhatsApp do dono, o nome da clínica, o modelo
`indicacao-mes-ganho` e o mês. O texto do modelo fica no `maria/conhecimento.md`, no PR do código. No check-in do 30º
dia, o evento leva o link da clínica.

## 4. A árvore e os toques

### 4.1 No painel (só o dono)

```mermaid
flowchart LR
  C[Conta] --> AW[Assinatura e WhatsApp]
  AW --> PP[Plano e pagamento<br/>o mês grátis na próxima cobrança]
  AW --> WA[WhatsApp da clínica]
  AW --> IN[Indicar uma clínica<br/>novo]
  IN --> L["Compartilhar o link"]
  IN --> CP["Copiar o link"]
  PP --> IN
```

- **Conta › Assinatura e WhatsApp › Indicar uma clínica** (nova linha, depois de "WhatsApp da clínica"), com o valor
  "N meses a usar". Molde D (a lista de Conta) e, dentro, uma página de um assunto só.
- **Uma ação principal:** "Compartilhar o link" (abre o compartilhar do aparelho; sem ele, copia). "Copiar o link" é o
  secundário.
- **Toques:** do painel ao link compartilhado, 3 (Conta, no topo do celular ou no menu; "Indicar uma clínica";
  "Compartilhar o link"). "Assinatura e WhatsApp" é o título do grupo dentro de Conta, não um toque. Ver os meses grátis: 2 (Conta, "Plano e pagamento").
- **Na clínica em teste**, a página diz que a indicação abre depois do primeiro pagamento, sem link (I4).
- **A equipe não vê** a linha (é dinheiro, como Plano e pagamento, DEC-115).

### 4.2 Na Central

```mermaid
flowchart LR
  H[Hoje: Precisa da sua atenção<br/>N indicações para conferir] -->|1 toque| I1[A indicação]
  F[Financeiro: bloco Indicações] -->|"Ver as indicações"| L[Financeiro › Indicações<br/>Para conferir · Em andamento ·<br/>Meses ganhos · Não valeram]
  L -->|1 toque| I1
  I1 -->|"Vale" ou "Não vale", nível 1, motivo| R[registro e Desfazer até a primeira cobrança]
  FI[Clientes › ficha › Cobrança<br/>bloco Indicação] -->|"Ver as indicações"| L
```

- **Hoje:** "N indicações para conferir" em "Precisa da sua atenção" (atenção). Do Hoje à decisão: 3 toques (a linha,
  "Vale" ou "Não vale", o confirmar da janela).
- **Financeiro › Indicações:** uma lista com filtros, porque as quatro visões são do mesmo conteúdo; o mais antigo
  primeiro em "Para conferir". No celular, Financeiro está em Mais: Mais › Financeiro › "Ver as indicações", 3 toques.
- **A indicação:** quem indicou, quem foi indicada, o código, o que bate, a linha do tempo e as duas ações. "Não vale"
  é a principal quando a regra diz que não vale; "Vale" pede o motivo (nível 1) e dá para desfazer até a primeira
  cobrança do indicado.
- **A ficha › Cobrança:** o bloco "Indicação" (quem a indicou, o código dela, quem ela indicou e os meses), com
  "Ver as indicações" filtrado pela clínica, e a cobrança removida marcada na foto do Asaas.

### 4.3 Os nomes (entram no dicionário, `mapa/painel-novo.md` seção 2, no PR do código)

| Coisa | Painel | Central | Site e e-mails | Servidor |
| --- | --- | --- | --- | --- |
| O programa | **Indicar uma clínica** (a linha e a página) | **Indicações** (o bloco e a lista) | "indicação" | `indicacoes`, `indicacao_ligada` |
| O link | **Seu link de indicação**; "Compartilhar o link", "Copiar o link" | Código dela | o link do contratar com `?indicacao=` | `cadastro.indicacao_codigo` |
| O prêmio de quem indica | **mês grátis** ("1 mês grátis por indicação") | Meses grátis (ganhos, usados, a usar) | "1 mês grátis" | `indicacoes.estado` |
| O prêmio de quem é indicado | **15% de desconto na primeira mensalidade** | Descontos de 15% | o mesmo | `indicacoes.desconto_valor` |
| Os estados | Em teste, Aguardando, Mês ganho, Não valeu | Para conferir, Em andamento, Meses ganhos, Não valeram | — | `em_teste`, `conferir`, `pagou`, `mes_ganho`, `mes_usado`, `nao_valeu` |
| A decisão do Jean | — | **Vale**, **Não vale** | — | `indicacao_marcar` |

**Textos (UX writing):** o vazio "Nenhuma indicação ainda. Quando uma clínica criar a conta pelo seu link, ela aparece
aqui, com o estado."; o mês a usar "A cobrança de 15/01/2027 não vai sair."; o contratar "Você chegou pela indicação de
uma clínica cliente: 15% de desconto na primeira mensalidade, se continuar depois do teste."

## 5. O que muda quando o código vier

| Onde | O quê |
| --- | --- |
| SQL novo | a tabela `indicacoes`, os tipos `desconto_primeira` e `indicacao_mes` e o índice único parcial da `central_pedidos_asaas`, as colunas do `cadastro`, a chave `indicacao_ligada`, o sorteio do código, a `rx_conta_pedir` e a `rx_conta_confirmar` com o código, a `rx_conta_pagar` com a conferência do CPF ou CNPJ, a `rx_indicacao_desconto`, as funções da Central (`rx_central_indicacoes`, a `indicacao_marcar` no nível 1) e o gatilho para a `maria_saida` |
| Workflow 20 | o `indicacao` no corpo do `conta_pedir` (só repassa ao banco) |
| Workflow 24 | `indicacao_ver` (só o dono), o mês grátis no resumo da assinatura e, no `assinatura_escolher_plano`, a conferência do CPF ou CNPJ (pela `rx_conta_pagar`) |
| Workflow 30 | os 15% depois de "Primeira cobrança"; o esperado da `indicacoes` no "Entender evento"; o Pagou da indicação no "Marcar Pago"; o e-mail com a linha do desconto |
| Workflow 31 | a rodada diária dos 7 dias com o `GET` do pagamento; o pedido `indicacao_mes` com o `GET` antes do `DELETE`; o `desconto_primeira` de novo depois de um `atualizar_valor` de quem tem a indicação válida e ainda não pagou |
| Workflow 04 | `indicacoes`, `indicacao`, `indicacao_marcar`; o `inicio` com `indicacoes_conferir`; a ficha com a indicação |
| Workflow 44 | nada: o `mensagem.pedido` entra na `maria_eventos` num SQL próprio, quando o touch point ligar |
| `rxsync` | o contratar (a linha e o código repassado), o painel (a linha, a página, o Plano e pagamento), a Central (Hoje, Financeiro, a lista, a indicação, a ficha), a página das regras com os preços oficiais, os Termos v13 e a Política seguinte, e a lista dos caminhos gravada de novo |
| Mapa | `financeiro.md`, `clientes.md`, `central.md`, `painel-novo.md`, `banco.md`, `funcionalidades.md` |
| `maria/conhecimento.md` | o modelo `indicacao-mes-ganho` e as regras, sem "R$" (preço só por marcador) |

**O plano de testes (sandbox, a clínica de teste da cobrança):** o desconto na primeira cobrança pelo `POST` e pelo
`PUT`; a conferência de valor do 30 com e sem a indicação; o 31 sem desfazer o desconto (o `asaas_valor` cheio); a troca de
plano e de ciclo antes do pagamento; congelar e reativar, e a assinatura recriada sem desconto duas vezes; o estorno e o
chargeback antes e depois do mês; o `DELETE` de cobrança de cartão antes da captura e de boleto; a cobrança removida que
foi paga; duas indicações no mesmo dia; o anual à vista com a assinatura à frente; duas clínicas do mesmo CNPJ.

**A ordem dos PRs (DEC-297), cada um com o ok do Jean:** 1) o banco e a Central (tudo desligado; dá para conferir à mão; saiu: `sql/147` e o 04);
2) os 15% e o mês grátis no 30 e no 31, testados no sandbox com a clínica de teste da cobrança (saiu: `sql/148` e o 30,
DEC-298; o Pix combinado e o anual à vista de quem indicou vão para conferir); 3) o painel, o contratar,
os Termos v13 e a Política (saiu: `sql/149`, o 24 e o `rxsync`, DEC-299; a ação do painel é a `assinatura_indicacao`); 4) ligar a `indicacao_ligada` e, no `rxsync`, a linha dos 15% do contratar (`INDICACAO_LIGADA`) (saiu: `sql/236`, DEC-427); 5) o aviso do mês ganho, por e-mail (saiu: `sql/255`, DEC-454, no lugar do touch point da Maria).

**Medição:** indicações por mês, a parte que vira pagante (comparada com quem chega sem indicação), o total dos
descontos e dos meses, e as que foram para conferir.

## 6. A pesquisa: o que o Asaas faz de verdade

**Como o 30 cria a assinatura hoje** (`n8n/30 - Financeiro - Cobrança Asaas.json`): o "Quem cobrar" monta
`assinatura_payload` com `billingType: UNDEFINED`, `value` (o `valor_mensal`), `nextDueDate`, `cycle` (`MONTHLY` no
mensal e no anual em 12x, `YEARLY` no anual à vista), `description` e `externalReference` (o `cliente_id`); o "Criar
assinatura" faz o `POST /subscriptions`; a "Primeira cobrança" lê `GET /subscriptions/{id}/payments`; a Implantação
completa é uma cobrança avulsa separada (`POST /payments`, `externalReference` com `taxa:`). O "Entender evento" confere
o valor do primeiro pagamento com o `asaas_valor` (ou o `valor_mensal`) e, se não bate, manda "valor divergente". A
Central nunca chama o Asaas: grava o pedido na `central_pedidos_asaas` e o 31 executa (os tipos `proxima_cobranca`,
`mudar_vencimento` e `cancelar_cobranca` já existem, `sql/029`).

**O que a documentação pública diz** (fontes na seção 10):

| Pergunta | O que o Asaas faz | Consequência para o desenho |
| --- | --- | --- |
| Desconto só na primeira cobrança da assinatura? | **Não existe.** O campo `discount` da assinatura (`value`, `dueDateLimitDays`, `type` FIXED ou PERCENTAGE) é um desconto por pagar até N dias antes do vencimento e vale "sobre o valor da cobrança", em cada cobrança gerada. Assinatura com desconto não recebe a oferta do Pix Automático (erro 400). | **Não usar o `discount`.** Os 15% pelo n8n: depois de criar a assinatura, o 30 muda o valor da primeira cobrança. A documentação descreve o `PUT /payments/{id}` com `billingType`, `value` e `dueDate` obrigatórios; o `mudar_vencimento` de hoje usa `POST /payments/{id}` só com o `dueDate`. Os dois jeitos ficam para conferir no sandbox. A mudança de valor gera o `PAYMENT_UPDATED`; mudar a cobrança cancela a instrução do Pix Automático. |
| Mudar uma cobrança já gerada? | Sim, enquanto aguarda pagamento ou vencida. Mudar a assinatura só vale para as próximas, menos com `updatePendingPayments: true`, que muda todas as pendentes. | Nunca mudar o valor da assinatura para dar o desconto (pegaria as próximas); só a cobrança. E o `atualizar_valor` do 31 (que usa o `updatePendingPayments`) desfaz o desconto: por isso o `asaas_valor` fica cheio e o 31 pede o desconto de novo depois de uma troca de plano (seção 2.2). |
| Crédito do cliente para abater na próxima cobrança? | **Não existe** na API pública (o único "crédito" do Asaas é o promocional da conta do lojista, para tarifas). | O mês grátis pelo n8n: **remover a próxima cobrança pendente** (`DELETE /payments/{id}`). A remoção gera `PAYMENT_DELETED`, não é estorno, não encerra a assinatura e a cobrança pode ser restaurada com o mesmo id (o desfazer). |
| Quando a próxima cobrança existe? | O Asaas gera a cobrança da assinatura 40 dias antes do vencimento (a conta pode mudar para 14 ou 7). | Quase sempre há uma cobrança pendente para remover; se não houver, o 31 espera. Remover só a que vence daqui a 3 dias ou mais (Q-IND-5), para a clínica não pagar e depois ver a cobrança sumir. |
| Pular uma mensalidade? | Não existe; o mais perto é desativar a assinatura (`INACTIVE`) ou mudar o `nextDueDate`, que só pega a próxima ainda não gerada. | No anual à vista, mudar o vencimento da anuidade pendente e o `nextDueDate` (Q-IND-3). |
| Cobrança de valor zero? | A documentação não traz; não usar. | Por isso remover, e não zerar. |

**O que tem de ser feito pelo n8n (e não pelo Asaas):** a regra dos 15% (qual cobrança, quanto, só uma vez), a conta
dos 7 dias, a conferência de estorno e de cancelamento antes de dar o mês, o saldo de meses e qual cobrança remover, a
autoindicação e o registro. **A conferir no sandbox, no PR 2 do código:** a mudança de valor da primeira cobrança logo
depois de criada, pelo `POST /payments/{id}` (como o `mudar_vencimento` de hoje) e pelo `PUT` com os campos obrigatórios;
os e-mails que o Asaas manda ao cliente (a cobrança criada com o valor cheio e, depois, a alterada; a clínica com
`sem_avisos` não recebe); o `DELETE` de uma cobrança de assinatura no cartão de crédito antes da captura; que a
assinatura não recria a cobrança removida; e o que o `GET /payments/{id}` devolve nos estados `REFUND_*` e
`CHARGEBACK_*`. Fora do desenho: o `DELETE` com uma autorização de Pix Automático ativa, que a documentação não descreve.

**A alternativa descartada para os 15%:** a assinatura com o primeiro vencimento no mês 2 e uma cobrança avulsa de 85%
no mês 1. Funciona sem `PUT`, mas muda o "Primeira cobrança", o link de pagamento e o "Marcar Pago" (a primeira
mensalidade deixa de ser da assinatura). Fica como reserva, se o sandbox mostrar problema no `PUT`.

## 7. A pesquisa: como os programas de indicação se protegem

| Prática | Quem diz | Aqui |
| --- | --- | --- |
| Dar o prêmio só depois de o indicado virar pagante e passar o prazo de devolução e de estorno (30 a 60 dias é o comum; um fornecedor confere no 31º dia se a assinatura está paga e ativa) | Icodrip; Friendbuy, na integração com a Chargebee; GrowSurf | o mês só depois do pagamento confirmado **e** dos 7 dias para desistir (a oferta oficial), com a conferência de estorno e cancelamento antes |
| Recompensa dupla, com link ou código por cliente | Stripe e Chargebee (programas descritos), Dropbox; GrowSurf (o desconto do indicado na hora) | 15% para o indicado e 1 mês para quem indica |
| Conferir autoindicação pelo e-mail, pelo IP, pelo meio de pagamento (o cartão vale mais que o e-mail) | Icodrip; DEV Community (Stripe) | o CPF ou CNPJ, o WhatsApp, o e-mail e o cliente do Asaas (que o Asaas junta pelo documento); o cartão o RXSync não vê; o IP não, para não guardar dado novo |
| Não rejeitar sozinho: há autoindicação legítima (a agência, o mesmo dono de duas clínicas) | Rewardful | "Para conferir", e o Jean decide ("Vale" ou "Não vale") |
| Limite ou alerta de volume por período | Icodrip; refgrow | o Jean pediu sem limite: só um alerta acima de 3 indicações pagas em 30 dias (Q-IND-10) |
| Prêmio em crédito de serviço, não em dinheiro | Chargebee (créditos), GrowSurf | o mês grátis não vira dinheiro |
| Verificar o e-mail no cadastro | Icodrip | já existe: a conta só nasce pelo código no e-mail (DEC-280), e um teste por WhatsApp |

## 8. Os riscos

| # | Risco | Como o desenho cuida |
| --- | --- | --- |
| R-1 | O primeiro pagamento com 15% vira "valor divergente" no 30 | o "Entender evento" lê o esperado da `indicacoes.valor_primeira` |
| R-1a | O 31 desfaz o desconto (o "Decidir" compara o `asaas_valor` com o `valor_mensal` e pede o `atualizar_valor` com `updatePendingPayments`) | o `asaas_valor` fica cheio; depois de uma troca de plano, o 31 pede o `desconto_primeira` de novo |
| R-2 | A mudança de valor falha depois da assinatura criada: a cobrança sai cheia | a indicação vai para conferir, com a resposta; o desconto não se perde: o Jean repete o pedido antes do vencimento ou combina o valor; nunca "Não valeu" |
| R-3 | Remover uma cobrança que a clínica já pagou ou está pagando | só da assinatura dela, sem taxa, `PENDING` e vencendo daqui a 3 dias ou mais na foto; `GET` na hora, logo antes do `DELETE`; a paga depois de removida, Q-IND-15 |
| R-4 | Dar o mês a quem desistiu ou foi estornado | `GET /payments/{id}` do pagamento do indicado na hora, com os `REFUND_*` e `CHARGEBACK_*` (o 30 ignora o estorno e a foto é diária); o cancelamento e o pedido de cancelamento no `cadastro`; depois do mês, Q-IND-14 |
| R-5 | Duas indicações no mesmo dia removem a mesma cobrança | o índice único parcial na `central_pedidos_asaas` (hoje ela não tem) e o estado "Usando" na `indicacoes`, criados no SQL do código |
| R-5a | O desconto duas vezes (a assinatura recriada ao congelar e reativar ou ao trocar o ciclo) | a `rx_indicacao_desconto` recusa a indicação com `desconto_valor` ou `pago_em`; no plano de testes |
| R-5b | A remoção tirar a cobrança de outra clínica do mesmo CNPJ | o filtro pela `asaas_assinatura_id` da clínica e `taxa = false`, como no `sql/113`; nunca pelo `asaas_cliente_id` |
| R-6 | Autoindicação para não pagar | a conferência em três momentos (confirmar a conta, pagar, criar no Asaas) e o Jean decide |
| R-7 | A clínica que paga por Pix combinado | o mês vai para conferir; o Jean lança à mão |
| R-8 | A clínica que indicou vê se a outra pagou | o nome da indicada só aparece depois que ela paga; antes, "Uma clínica em teste" (Q-IND-7) |
| R-9 | O código adivinhado | 6 letras e números sorteados no banco, sem consulta pública e com os limites do `conta_pedir` |
| R-10 | Tudo no sandbox até a troca do Asaas (#66) | o PR 2 do código é testado com a clínica de teste da cobrança; a produção é o último PR da #66 |
| R-11 | A nota fiscal (quando o NFS-e ligar) | a cobrança com desconto sai com o valor menor; a removida não tem nota; o contador confere (já é a regra do 30) |
| R-12 | Mudar os Termos sem aviso | as regras nos Termos v13, com o aviso de 30 dias como na DEC-262, e a indicação só liga depois (Q-IND-11) |
| R-13 | A Maria prometer prêmio que não existe | ela só fala do mês pelo modelo `indicacao-mes-ganho`, disparado pelo banco; as regras no `conhecimento.md` sem "R$" |

## 9. As questões, respondidas (DEC-297)

O Jean aceitou cada sugestão abaixo como está, em 07/12/2026; o texto ficou como foi perguntado, e a regra é a sugestão.

- **Q-IND-1 (autoindicação, regra "a confirmar" da 7.14):** o mesmo CPF ou CNPJ, WhatsApp, e-mail ou cliente do Asaas
  de quem indicou. Sugestão: não dá nada sozinho e vai para "Para conferir", que nunca vira "Não valeu" sem o Jean; ele
  diz "Vale" (por exemplo, duas clínicas do mesmo dono) ou "Não vale". O "Vale" antes de o indicado pagar aplica os 15%
  na cobrança em aberto (o `desconto_primeira`); o "Vale" depois de o indicado pagar o valor cheio não devolve nada a
  ele (os 15% eram da primeira cobrança) e só libera o mês de quem indicou, 7 dias depois do pagamento. O "Vale" se
  desfaz até a primeira cobrança do indicado ser paga.
- **Q-IND-2 (desistência, regra "a confirmar"):** quem desiste nos 7 dias com devolução não gera o mês. Hoje o 30 conta
  o arrependimento da `data_aceite` (o aceite dos Termos); no teste grátis, o aceite é 7 dias antes do primeiro
  pagamento. Sugestão: para a indicação, os 7 dias contam do pagamento confirmado (a oferta "7 dias para desistir com
  devolução integral"); quem cancela depois deles não tira o mês já ganho.
- **Q-IND-3 (anual, regra "a confirmar"):** o anual ganha mais um mês no fim. Sugestão: no anual à vista, a próxima
  anuidade vence 1 mês depois por mês ganho (sem voltar a data quando a assinatura já está à frente, como no
  `sql/113`); no anual em 12x, a próxima parcela não sai, como no mensal.
- **Q-IND-4 (Asaas, os 15%):** o Asaas não tem desconto só na primeira cobrança. Sugestão: o valor da primeira cobrança
  muda depois de criar a assinatura (seção 6); o valor com desconto só na `indicacoes`; no anual à vista, 15% de 1/12 da
  anuidade; nunca na Implantação completa.
- **Q-IND-5 (Asaas, o mês grátis):** o Asaas não tem crédito. Sugestão: o 31 remove a próxima mensalidade pendente da
  assinatura de quem indicou (sem taxa) que vence daqui a 3 dias ou mais, conferida na hora antes do `DELETE`.
- **Q-IND-6 (quem pode indicar):** sugestão: só a clínica que já pagou a primeira mensalidade, não interna, não
  cancelada nem suspensa; a do Pix combinado pode, e o mês dela vai para conferir.
- **Q-IND-7 (o que a clínica que indicou vê):** a prancheta (I2) mostra o nome da indicada, a data em que ela pagou e o
  estado dela (em teste, aguardando, não valeu). Sugestão: o nome e a data só depois que ela paga; antes, "Uma clínica em
  teste", sem data; o motivo do "Não valeu" nunca. Se o Jean achar que é demais, a tela mostra só os estados, sem nomes
  nem datas.
- **Q-IND-8 (o contratar pelo link):** sugestão: só a linha "Você chegou pela indicação de uma clínica cliente", sem o
  nome de quem indicou e sem consulta do código pelo navegador.
- **Q-IND-9 (meses a usar ao cancelar):** sugestão: acabam com o contrato, sem virar dinheiro nem passar a outra clínica.
- **Q-IND-10 (volume):** sem limite, como o Jean decidiu. Sugestão: só um alerta para conferir quando uma clínica tiver
  mais de 3 indicações pagas em 30 dias, sem bloquear.
- **Q-IND-11 (Termos e Política):** a 7.14 diz que o PR 17c sobe a versão, e os Termos v12 estão sendo escritos agora
  para o contratar novo. Sugestão: as regras num anexo dos **Termos v13** e o dado novo (quem indicou quem, o código e
  os meses) na **Política seguinte** à que estiver vigente, no PR 3 do código, com o aviso de 30 dias aos clientes como
  na DEC-262; a indicação só liga depois.
- **Q-IND-12 (prazo de guarda):** sugestão: as indicações ficam 5 anos depois do fim do contrato de quem indicou, como o
  cadastro, porque mudam o valor cobrado.
- **Q-IND-13 (o link):** sugestão: o link vai direto ao contratar (um toque a menos para o indicado), e a página das
  regras, com os preços oficiais, fica ligada na linha da indicação e no painel.
- **Q-IND-14 (estorno ou chargeback depois do mês lançado):** o cartão pode ter chargeback muito depois dos 7 dias.
  Sugestão: os 7 dias valem também no cartão; depois do mês lançado, o mês fica e a cobrança removida não é restaurada,
  e o Jean decide caso a caso pela Central (com o "restaurar" do Asaas só por pedido dele).
- **Q-IND-15 (a cobrança removida que foi paga):** o boleto ou o Pix podem ter sido baixados antes da remoção.
  Sugestão: o pagamento vira pagamento antecipado da próxima mensalidade (o Jean lança), e o mês grátis continua.
- **Q-IND-16 (o lead com dois códigos):** sugestão: fica o primeiro; o segundo link não troca.
- **Q-IND-17 (o tamanho do código):** sugestão: 6 letras e números, sem os que se confundem (0 e O, 1 e I), sorteados
  no banco; com 6, sem consulta pública e com os limites do `conta_pedir`, adivinhar não compensa.
- **Q-IND-18 (o IP):** os programas de fora também comparam o IP. Sugestão: não usar, para não guardar dado novo; o
  CPF ou CNPJ, o WhatsApp, o e-mail e o cliente do Asaas bastam.
- **Q-IND-19 (o valor divergente):** sugestão: o pagamento que não é nem o cheio nem o com desconto segue o
  `pago_verificar` de hoje, e a indicação espera o Jean marcar o pagamento.

## 10. Fotos

Em 390 px (celular), 820 px (iPad em pé) e 1024 px (iPad deitado e computador), da prancheta.

| Tela | 390 px | 820 px | 1024 px |
| --- | --- | --- | --- |
| I1 · Conta: a linha "Indicar uma clínica" | [foto](fotos/indicacao/i1-390.png) | [foto](fotos/indicacao/i1-820.png) | [foto](fotos/indicacao/i1-1024.png) |
| I2 · Indicar uma clínica: o link, os meses e as indicações | [foto](fotos/indicacao/i2-390.png) | [foto](fotos/indicacao/i2-820.png) | [foto](fotos/indicacao/i2-1024.png) |
| I3 · Ainda sem indicações | [foto](fotos/indicacao/i3-390.png) | [foto](fotos/indicacao/i3-820.png) | [foto](fotos/indicacao/i3-1024.png) |
| I4 · Em teste grátis: abre depois do primeiro pagamento | [foto](fotos/indicacao/i4-390.png) | [foto](fotos/indicacao/i4-820.png) | [foto](fotos/indicacao/i4-1024.png) |
| I5 · Plano e pagamento com o mês grátis | [foto](fotos/indicacao/i5-390.png) | [foto](fotos/indicacao/i5-820.png) | [foto](fotos/indicacao/i5-1024.png) |
| S1 · O contratar pelo link | [foto](fotos/indicacao/s1-390.png) | [foto](fotos/indicacao/s1-820.png) | [foto](fotos/indicacao/s1-1024.png) |
| C1 · Hoje: 1 indicação para conferir | [foto](fotos/indicacao/c1-390.png) | [foto](fotos/indicacao/c1-820.png) | [foto](fotos/indicacao/c1-1024.png) |
| C2 · Financeiro: o bloco Indicações | [foto](fotos/indicacao/c2-390.png) | [foto](fotos/indicacao/c2-820.png) | [foto](fotos/indicacao/c2-1024.png) |
| C3 · Indicações › Para conferir | [foto](fotos/indicacao/c3-390.png) | [foto](fotos/indicacao/c3-820.png) | [foto](fotos/indicacao/c3-1024.png) |
| C4 · Indicações › Em andamento | [foto](fotos/indicacao/c4-390.png) | [foto](fotos/indicacao/c4-820.png) | [foto](fotos/indicacao/c4-1024.png) |
| C5 · A indicação | [foto](fotos/indicacao/c5-390.png) | [foto](fotos/indicacao/c5-820.png) | [foto](fotos/indicacao/c5-1024.png) |
| C6 · "Vale", com o motivo (nível 1) | [foto](fotos/indicacao/c6-390.png) | [foto](fotos/indicacao/c6-820.png) | [foto](fotos/indicacao/c6-1024.png) |
| C7 · A ficha › Cobrança: o bloco Indicação | [foto](fotos/indicacao/c7-390.png) | [foto](fotos/indicacao/c7-820.png) | [foto](fotos/indicacao/c7-1024.png) |

## Fontes

| Fonte | Endereço | Data |
| --- | --- | --- |
| Asaas, "Criar nova assinatura" (o `discount`, o `nextDueDate`, o `maxPayments`) | https://docs.asaas.com/reference/criar-nova-assinatura | atualizada em 08/09/2026, vista em 06/12/2026 |
| Asaas, "Atualizar cobrança existente" (os campos obrigatórios, o `discount`, o `PAYMENT_UPDATED`) | https://docs.asaas.com/reference/atualizar-cobranca-existente | atualizada em 08/09/2026, vista em 06/12/2026 |
| Asaas, "Excluir cobrança" (`DELETE /v3/payments/{id}`, `PAYMENT_DELETED`, restaurar) | https://docs.asaas.com/reference/excluir-cobranca | atualizada em 08/09/2026, vista em 06/12/2026 |
| Asaas, "Atualizar assinatura existente" (`updatePendingPayments`, o `nextDueDate` só na próxima não gerada) | https://docs.asaas.com/reference/atualizar-assinatura-existente | vista em 06/12/2026 |
| Asaas, "FAQ - Assinaturas" (a cobrança gerada 40 dias antes; 14 ou 7 por ajuste; `INACTIVE`) | https://docs.asaas.com/docs/faq-assinaturas | atualizada em 26/08/2026, vista em 06/12/2026 |
| Asaas, "Criando uma assinatura" (as mudanças só nas próximas cobranças) | https://docs.asaas.com/docs/criando-uma-assinatura | atualizada em 26/08/2026, vista em 06/12/2026 |
| Asaas, "Oferta automática de Pix Automático em assinaturas via API" (assinatura com desconto não recebe a oferta) | https://docs.asaas.com/docs/oferta-automática-de-pix-automático-em-assinaturas-via-api | vista em 06/12/2026 |
| Icodrip, "Affiliate Fraud Prevention" (fornecedor) | https://icodrip.com/blog/affiliate-fraud-prevention | [sem data], vista em 06/12/2026 |
| Rewardful, "Self-referral fraud detection for SaaS founders" (fornecedor) | https://www.rewardful.com/articles/self-referral-fraud-detection-for-saas-founders | [sem data], vista em 06/12/2026 |
| DEV Community, "Self-referral and coupon leaks: the affiliate fraud checks worth building on Stripe" | https://dev.to/mihirkanzariya/self-referral-and-coupon-leaks-the-affiliate-fraud-checks-worth-building-on-stripe-1376 | [sem data], vista em 06/12/2026 |
| GrowSurf, "Referral fraud" e a integração com a Chargebee (fornecedor) | https://growsurf.com/glossary/referral-fraud/ e https://docs.growsurf.com/integrations/chargebee | [sem data], vistas em 06/12/2026 |
| Friendbuy, "Chargebee integration" (fornecedor; a conferência no 31º dia) | https://help.friendbuy.com/en/articles/1496574-chargebee-integration | [sem data], vista em 06/12/2026 |
| Chargebee, "Setting up your own referral program" | https://www.chargebee.com/docs/billing/2.0/kb/customers/setting-up-your-own-referral-program | [sem data], vista em 06/12/2026 |
| SaaSquatch, "Referral security" (fornecedor) | https://docs.saasquatch.com/developer/referral-security/ | [sem data], vista em 06/12/2026 |
| O plano da Maria, seção 7.14 e linha 17c (DEC-249 do `marialuisa-sistema`) | no repositório | 2026 |
