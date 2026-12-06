# O programa de indicação: o fluxo, o encaixe, a pesquisa e a prancheta

<!-- caminhos-antigos: começo (documento de trabalho: cita os caminhos da proposta, que só existem depois do código; DEC-208) -->

**O que é:** o desenho do programa de indicação do RXSync, a linha 17c do plano da Maria
(`docs/planos/maria-funcionaria.md` do `marialuisa-sistema`, seção 7.14, DEC-249 de lá). O caminho é o do ADR 0004 do
`saas-standards` e do [método](metodo.md): o fluxo e o encaixe (este documento), a pesquisa, a prancheta em HTML e, só
com o ok do Jean, o código. **Para quem:** o Jean, que aprova pelas fotos e responde as questões da seção 9, e a sessão
que vai escrever o código depois. **É dinheiro: alto risco.** Nada aqui muda cobrança, banco ou workflow.

**Estado:** o desenho saiu para o Jean aprovar ([DEC-287](../decisoes.md#dec-287)); o código só depois do ok dele às
fotos e às questões Q-IND-1 a Q-IND-13.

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
  da primeira cobrança no Asaas (seção 6).
- **O mês grátis** nasce 7 dias depois do pagamento confirmado do indicado, se ele não desistiu, e é usado pelo 31: a
  próxima cobrança pendente de quem indicou é removida no Asaas, pela fila `central_pedidos_asaas`. Acumula: um mês por
  cobrança.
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

- O código só vale de uma clínica que já pagou a primeira mensalidade, não interna e não cancelada (Q-IND-6).
- O link não diz quem indicou e o contratar não consulta o código (Q-IND-8): quem tenta códigos ao acaso não descobre
  nada. Código errado não dá erro; a conta nasce sem indicação.
- O lead que já tinha um código fica com o primeiro (o segundo link não troca).

### 2.2 Do teste ao pagamento (os 15%)

```mermaid
flowchart TD
  P[o indicado toca em Escolher o plano, em Conta › Plano e pagamento: CPF ou CNPJ] --> Q{o CPF ou CNPJ bate com o de quem indicou?}
  Q -- sim --> R[(indicacoes: Para conferir)]
  Q -- não --> S[o 30 cria o cliente e a assinatura no Asaas, como hoje]
  S --> T{o cliente do Asaas é o mesmo de quem indicou?}
  T -- sim --> R
  T -- não --> U[o 30 lê a primeira cobrança e muda o valor para 85%: PUT /payments/id]
  U --> V[(indicacoes: desconto_valor, cobranca_id; cadastro.asaas_valor = o valor com desconto)]
  V --> W[e-mail com o link: primeira mensalidade com 15% de desconto, por indicação]
  R --> X[a cobrança sai cheia; se o Jean disser Vale antes do pagamento, o 30 aplica os 15% na cobrança em aberto]
```

- Os 15% são só sobre a primeira mensalidade, nunca sobre a Implantação completa (que é outra cobrança, `taxa:`).
- No anual à vista, os 15% são de um mês: 15% de 1/12 da anuidade, descontados da primeira anuidade (Q-IND-4).
- O 30 confere o valor pago no "Entender evento" (auditoria #15): o esperado passa a ser o valor com desconto, senão o
  primeiro pagamento vira "valor divergente".

### 2.3 Do pagamento ao mês grátis

```mermaid
flowchart TD
  A[Asaas: PAYMENT_CONFIRMED ou RECEIVED da primeira mensalidade do indicado] --> B[o 30 marca Pago, como hoje]
  B --> C[(indicacoes: Pagou, pago_em, libera_em = pago_em + 7 dias)]
  C --> D[o 31, todo dia às 8h10: as indicações com libera_em até hoje]
  D --> E{o indicado desistiu, pediu cancelamento, foi estornado ou está para conferir?}
  E -- sim --> F[(indicacoes: Não valeu, motivo)]
  E -- não --> G[(indicacoes: Mês ganho)]
  G --> H[(maria_saida: mensagem.pedido, modelo indicacao-mes-ganho, para quem indicou)]
  G --> I[Central: aviso em Avisos, Financeiro; o resumo do dia conta]
  G --> J[o 31: a próxima cobrança pendente de quem indicou, na foto do Asaas]
  J --> K{há mensalidade PENDING vencendo daqui a 3 dias ou mais?}
  K -- não --> L[espera a próxima rodada: o Asaas gera a cobrança até 40 dias antes]
  K -- sim --> M[(central_pedidos_asaas: indicacao_mes, DELETE /payments/id)]
  M --> N[o 31 executa a fila; deu certo: indicacoes Mês usado, com a cobrança e o vencimento]
  M --> O[deu errado: Para conferir, com a resposta do Asaas]
  H --> P[o 44 manda à Maria; ela avisa a clínica no WhatsApp]
```

- **Acumula:** cada mês ganho usa uma cobrança. Com 2 meses a usar, a próxima sai e, no ciclo seguinte, a outra.
- **Anual** (Q-IND-3): à vista, o mês grátis adia a próxima anuidade em 1 mês (`proxima_cobranca` e `mudar_vencimento`,
  que a fila já tem); em 12x, a próxima parcela não sai, como no mensal.
- **Pix combinado fora do Asaas** (DEC-223): não há cobrança para remover; o mês ganho vai para conferir, e o Jean lança
  à mão no combinado.
- **Quem indicou cancelou:** os meses a usar acabam, sem virar dinheiro (Q-IND-9).
- **Desistiu depois dos 7 dias:** o mês já ganho fica (Q-IND-2).

### 2.4 Os estados da indicação (cada um com cor, ícone e palavra)

| Estado | Quando | Para a clínica que indicou | Na Central |
| --- | --- | --- | --- |
| **Em teste** | conta criada pelo link | "Em teste" (neutro, informação) | Em andamento |
| **Para conferir** | algo bate com quem indicou, ou o Asaas recusou | não aparece diferente: "Em teste" ou "Aguardando" | Para conferir (atenção, no Hoje) |
| **Pagou** | a primeira mensalidade paga | "Aguardando" (atenção, relógio), com a data do mês | Em andamento: "Mês grátis em 09/12" |
| **Mês ganho** | passaram os 7 dias sem desistência | "Mês ganho" (ok) | Meses ganhos |
| **Mês usado** | a cobrança foi removida | "Mês ganho", e o mês em Plano e pagamento | Meses ganhos, com a cobrança |
| **Não valeu** | o teste acabou sem pagar, desistiu nos 7 dias, autoindicação ou o Jean disse "Não vale" | "Não valeu" (neutro, x), sem dizer o motivo de outra clínica | Não valeram, com o motivo |

## 3. O que lê e grava em cada passo

| Passo | Workflow | Lê | Grava | Serviço de fora |
| --- | --- | --- | --- | --- |
| O código da clínica | 30 (ao marcar Pago) ou o SQL do código, para quem já pagou | `cadastro` | `cadastro.indicacao_codigo` (sorteado no banco, `rx_central_sorteio`, único) | — |
| Ver o link e as indicações | 24, ação nova `indicacao_ver` (só o dono, DEC-115) | `cadastro`, `indicacoes` | — | — |
| Criar a conta pelo link | 20, `conta_pedir` (`rx_conta_pedir`, a do `sql/138` copiada com a mudança) | `cadastro` (o código) | `cadastro.indicacao_recebida` no lead | — |
| Confirmar a conta | 20, `conta_confirmar` (`rx_conta_confirmar`) | `cadastro` dos dois, `painel_usuarios` | `indicacoes` (Em teste ou Para conferir) | — |
| O pagar | 24, `assinatura_escolher_plano` (`rx_conta_pagar`, `sql/137`) | o CPF ou CNPJ dos dois | `indicacoes` (Para conferir, se bate) | — |
| Os 15% | 30, "Quem cobrar" e um nó novo depois de "Primeira cobrança" | `cadastro`, `indicacoes` (pela função `rx_indicacao_desconto`) | `indicacoes.desconto_valor`, `cobranca_id`; `cadastro.asaas_valor` | Asaas `PUT /payments/{id}` |
| Pago | 30, "Marcar Pago" | `indicacoes` | `indicacoes` (Pagou, `pago_em`, `libera_em`) | — |
| O mês ganho | 31, todo dia | `indicacoes`, `cadastro`, `asaas_fotos` (estorno, cancelamento) | `indicacoes` (Mês ganho ou Não valeu); `maria_saida` (pelo gatilho); aviso pelo 02 | — |
| Usar o mês | 31, a fila | `asaas_fotos` de quem indicou | `central_pedidos_asaas` (`indicacao_mes`); `indicacoes` (Mês usado) | Asaas `DELETE /payments/{id}` (ou `POST /subscriptions/{id}` no anual à vista) |
| Conferir | 04, ações novas `indicacoes`, `indicacao`, `indicacao_marcar` (nível 1, com motivo) | `indicacoes`, `cadastro` | `indicacoes`, `central_registro` | — |
| O aviso da Maria | 44 | `maria_saida` | `maria_saida` (entregue) | a API da Maria (`mensagem.pedido`) |

**A tabela nova `indicacoes`** (um SQL novo, no próximo número livre, no PR do código): `id`, `quem_indicou` e
`indicado` (os `cliente_id`), `codigo`, `estado`, `motivo`, `criada_em`, `pago_em`, `libera_em`, `mes_ganho_em`,
`mes_usado_em`, `cobranca_removida` (o id do Asaas) e `vencimento_removido`, `desconto_valor`, `conferida_por` e
`conferida_em`. Guardada 5 anos depois do fim do contrato de quem indicou, como o cadastro (Q-IND-12). Colunas novas no
`cadastro`: `indicacao_codigo` e `indicacao_recebida`. A chave nova `indicacao_ligada` na `central_config` (nasce
desligada; sem ela, o link não aparece e o 20 ignora o código).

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
  "Compartilhar o link"). Ver os meses grátis: 2 (Conta, "Plano e pagamento").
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
| SQL novo | a tabela `indicacoes`, as colunas do `cadastro`, a chave `indicacao_ligada`, o sorteio do código, a `rx_conta_pedir` e a `rx_conta_confirmar` com o código, a `rx_conta_pagar` com a conferência do CPF ou CNPJ, a `rx_indicacao_desconto`, as funções da Central (`rx_central_indicacoes`, a `indicacao_marcar` no nível 1) e o gatilho para a `maria_saida` |
| Workflow 20 | o `indicacao` no corpo do `conta_pedir` (só repassa ao banco) |
| Workflow 24 | `indicacao_ver` (só o dono), o mês grátis no resumo da assinatura e, no `assinatura_escolher_plano`, a conferência do CPF ou CNPJ (pela `rx_conta_pagar`) |
| Workflow 30 | os 15% depois de "Primeira cobrança"; o esperado com desconto no "Entender evento"; o Pagou da indicação no "Marcar Pago"; o e-mail com a linha do desconto |
| Workflow 31 | a rodada diária dos 7 dias e o pedido `indicacao_mes` na fila |
| Workflow 04 | `indicacoes`, `indicacao`, `indicacao_marcar`; o `inicio` com `indicacoes_conferir`; a ficha com a indicação |
| Workflow 44 | nada: o `mensagem.pedido` entra na `maria_eventos` num SQL próprio, quando o touch point ligar |
| `rxsync` | o contratar (a linha e o código repassado), o painel (a linha, a página, o Plano e pagamento), a Central (Hoje, Financeiro, a lista, a indicação, a ficha), a página das regras com os preços oficiais, os Termos v13 e a Política seguinte, e a lista dos caminhos gravada de novo |
| Mapa | `financeiro.md`, `clientes.md`, `central.md`, `painel-novo.md`, `banco.md`, `funcionalidades.md` |
| `maria/conhecimento.md` | o modelo `indicacao-mes-ganho` e as regras, sem "R$" (preço só por marcador) |

**Ordem sugerida dos PRs, cada um com o ok do Jean:** 1) o banco e a Central (tudo desligado; dá para conferir à mão);
2) os 15% e o mês grátis no 30 e no 31, testados no sandbox com a clínica de teste da cobrança; 3) o painel, o contratar,
os Termos v13 e a Política; 4) ligar a `indicacao_ligada`; 5) o touch point da Maria.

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
| Desconto só na primeira cobrança da assinatura? | **Não existe.** O campo `discount` da assinatura (`value`, `dueDateLimitDays`, `type` FIXED ou PERCENTAGE) é um desconto por pagar até N dias antes do vencimento e vale "sobre o valor da cobrança", em cada cobrança gerada. Assinatura com desconto não recebe a oferta do Pix Automático (erro 400). | **Não usar o `discount`.** Os 15% pelo n8n: depois de criar a assinatura, o 30 muda o valor da primeira cobrança com `PUT /payments/{id}` (`billingType`, `value` e `dueDate` são obrigatórios). A mudança de valor gera o `PAYMENT_UPDATED`. |
| Mudar uma cobrança já gerada? | Sim, enquanto aguarda pagamento ou vencida (`PUT /payments/{id}`). Mudar a assinatura só vale para as próximas, menos com `updatePendingPayments: true`, que muda todas as pendentes. | Nunca mudar o valor da assinatura para dar o desconto (pegaria as próximas); só a cobrança. |
| Crédito do cliente para abater na próxima cobrança? | **Não existe** na API pública (o único "crédito" do Asaas é o promocional da conta do lojista, para tarifas). | O mês grátis pelo n8n: **remover a próxima cobrança pendente** (`DELETE /payments/{id}`). A remoção gera `PAYMENT_DELETED`, não é estorno, não encerra a assinatura e a cobrança pode ser restaurada com o mesmo id (o desfazer). |
| Quando a próxima cobrança existe? | O Asaas gera a cobrança da assinatura 40 dias antes do vencimento (a conta pode mudar para 14 ou 7). | Quase sempre há uma cobrança pendente para remover; se não houver, o 31 espera. Remover só a que vence daqui a 3 dias ou mais (Q-IND-5), para a clínica não pagar e depois ver a cobrança sumir. |
| Pular uma mensalidade? | Não existe; o mais perto é desativar a assinatura (`INACTIVE`) ou mudar o `nextDueDate`, que só pega a próxima ainda não gerada. | No anual à vista, mudar o vencimento da anuidade pendente e o `nextDueDate` (Q-IND-3). |
| Cobrança de valor zero? | A documentação não traz; não usar. | Por isso remover, e não zerar. |

**O que tem de ser feito pelo n8n (e não pelo Asaas):** a regra dos 15% (qual cobrança, quanto, só uma vez), a conta
dos 7 dias, a conferência de estorno e de cancelamento antes de dar o mês, o saldo de meses e qual cobrança remover, a
autoindicação e o registro. **A conferir no sandbox, no PR 2 do código:** o `PUT` da primeira cobrança logo depois de
criada (e o e-mail que o Asaas manda ao cliente com o `PAYMENT_UPDATED`, que a clínica com `sem_avisos` não recebe); o
`DELETE` de uma cobrança de assinatura no cartão de crédito antes da captura; e que a assinatura não recria a cobrança
removida.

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
| R-1 | O primeiro pagamento com 15% vira "valor divergente" no 30 | o esperado passa a ser o valor com desconto (`asaas_valor` gravado depois do `PUT`) |
| R-2 | O `PUT` falha depois da assinatura criada: a cobrança sai cheia | a indicação fica "Para conferir" com a resposta; o Jean corrige pela fila antes do vencimento |
| R-3 | Remover uma cobrança que a clínica já pagou ou está pagando | só `PENDING`, da foto do Asaas atualizada na hora, vencendo daqui a 3 dias ou mais; já paga, vai para a seguinte |
| R-4 | Dar o mês a quem desistiu ou foi estornado | o 31 confere o cancelamento, o pedido de cancelamento e a cobrança estornada na foto do Asaas antes de dar o mês |
| R-5 | Duas indicações no mesmo dia removem a mesma cobrança | um mês por cobrança; a fila não aceita dois pedidos para o mesmo id |
| R-6 | Autoindicação para não pagar | a conferência em três momentos (confirmar a conta, pagar, criar no Asaas) e o Jean decide |
| R-7 | A clínica que paga por Pix combinado | o mês vai para conferir; o Jean lança à mão |
| R-8 | A clínica que indicou vê se a outra pagou | o nome da indicada só aparece depois que ela paga; antes, "Uma clínica em teste" (Q-IND-7) |
| R-9 | O código adivinhado | 6 letras e números sorteados no banco, sem consulta pública e com os limites do `conta_pedir` |
| R-10 | Tudo no sandbox até a troca do Asaas (#66) | o PR 2 do código é testado com a clínica de teste da cobrança; a produção é o último PR da #66 |
| R-11 | A nota fiscal (quando o NFS-e ligar) | a cobrança com desconto sai com o valor menor; a removida não tem nota; o contador confere (já é a regra do 30) |
| R-12 | Mudar os Termos sem aviso | as regras nos Termos v13, com o aviso de 30 dias como na DEC-262, e a indicação só liga depois (Q-IND-11) |
| R-13 | A Maria prometer prêmio que não existe | ela só fala do mês pelo modelo `indicacao-mes-ganho`, disparado pelo banco; as regras no `conhecimento.md` sem "R$" |

## 9. Questões abertas para o Jean (cada uma com a sugestão)

- **Q-IND-1 (autoindicação, regra "a confirmar" da 7.14):** o mesmo CPF ou CNPJ, WhatsApp, e-mail ou cliente do Asaas
  de quem indicou não vale. Sugestão: não dá nada sozinho e vai para "Para conferir"; o Jean diz "Vale" (por exemplo,
  duas clínicas do mesmo dono) ou "Não vale", e o "Vale" só desfaz até a primeira cobrança do indicado.
- **Q-IND-2 (desistência, regra "a confirmar"):** quem desiste nos 7 dias com devolução não gera o mês. Sugestão: os 7
  dias contam do pagamento confirmado; quem cancela depois deles não tira o mês já ganho.
- **Q-IND-3 (anual, regra "a confirmar"):** o anual ganha mais um mês no fim. Sugestão: no anual à vista, a próxima
  anuidade vence 1 mês depois por mês ganho; no anual em 12x, a próxima parcela não sai, como no mensal.
- **Q-IND-4 (Asaas, os 15%):** o Asaas não tem desconto só na primeira cobrança. Sugestão: o 30 muda o valor da primeira
  cobrança depois de criar a assinatura (seção 6); no anual à vista, 15% de 1/12 da anuidade; nunca na Implantação
  completa.
- **Q-IND-5 (Asaas, o mês grátis):** o Asaas não tem crédito. Sugestão: o 31 remove a próxima mensalidade pendente que
  vence daqui a 3 dias ou mais (a que já foi paga fica, e o mês passa à seguinte); o aviso ao dono diz qual.
- **Q-IND-6 (quem pode indicar):** sugestão: só a clínica que já pagou a primeira mensalidade, não interna, não
  cancelada nem suspensa; a clínica do Pix combinado pode, e o mês dela vai para conferir.
- **Q-IND-7 (o que a clínica que indicou vê):** sugestão: o nome da indicada só depois que ela paga; antes,
  "Uma clínica em teste"; o motivo do "Não valeu" nunca.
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
