# O CRM dos leads na Central: o fluxo, o contrato e a prancheta

<!-- caminhos-antigos: começo (documento de trabalho: cita os caminhos da proposta, que só existem depois do código; DEC-208) -->

**O que é:** o desenho dos pedidos do Jean de 23/12/2026: cliente é só quem já paga, os leads viram um CRM que a Maria
também usa, e o Financeiro mostra a previsão. Decisões: [DEC-458](../decisoes.md#dec-458),
[DEC-459](../decisoes.md#dec-459) e [DEC-460](../decisoes.md#dec-460). Para quem escreve o código. A regra de cliente e a
receita valem desde o `sql/272`; o CRM, a API e as telas saíram desligados (DEC-485 e DEC-486), e a API com a Maria liga
com a Política v43 (DEC-487): o que está no ar é o do mapa ([central](../mapa/central.md)).

**Desde o `sql/285` ([DEC-496](../decisoes.md#dec-496)), Leads e Clientes são dois quadros, e a Maria cuida de todos:** a seção 13 vale no lugar do que as
seções 3, 4 e 10 dizem sobre onde cada clínica aparece, quem cuida e o "Para fazer". A regra de dinheiro da seção 3 continua inteira.

**A prancheta** (saiu do repositório do site quando o código ficou pronto): `_pranchetas/leads-crm.html` no `rxsync-website`, com dados inventados. As fotos estão na seção 10.

## 1. O que existe hoje

| O quê | De onde vem |
| --- | --- |
| O lead | `rx_leads_fontes`: `pedidos_demonstracao`, `mini_teste`, `chat_pedidos` e o `cadastro` "Lead sem aceite"; junta pelo telefone ou pelo e-mail |
| O estado | `leads_marcas`: a marca do Jean ("Já respondi", "Encerrar o lead") ou a da Maria |
| A etapa | `rx_leads_funil` (DEC-407): Sem resposta, Em conversa, Em teste, Contratou, Encerrados |
| O cliente | a tela Clientes mostra o `cadastro` inteiro, também o teste e o cadastro parado |
| O que a Maria devolve | o workflow 48 (`lead.atualizado`, 5 estados), o 46 (`pessoa.saiu`) e o 49 (ela pergunta o estado) |
| A receita | `rx_central_pagante` e `rx_central_valor_mes`, no Financeiro, em Métricas e na foto do dia |

### Por que "Sem resposta" não reflete a Maria

Contado em produção em 23/12/2026, só números. Quatro causas:

1. **Quem ela procurou não tem como entrar.** Ela trocou mensagem com 85 contatos da RXSync, 76 deles no papel da
   prospecção. A Maria só devolve quem veio pelo site, e a Central recusaria os outros ("lead desconhecido").
2. **O que é de antes não veio.** A devolução ligou em 14/12/2026. Das 10 pessoas do site sem conta, a Maria só contou
   algo de 3. Das outras 7, 4 nem foram a ela pela fila de avisos.
3. **Ela conta cada estado uma vez só por contato, para sempre.** Se a pessoa volta ao site, a Central põe o lead de novo
   em "Sem resposta" (a marca é mais velha que o pedido novo), e o aviso não se repete.
4. **O nome junta duas coisas:** "ninguém respondeu à pessoa" e "a pessoa não respondeu". O primeiro é trabalho nosso; o
   segundo é só um fato.

As causas 1 e 2 estão provadas pelos números. A 3 e a 4 saem da leitura do código dos dois lados.

## 2. O que o mercado faz, e o que aproveitamos

| Prática | Fonte | Aqui |
| --- | --- | --- |
| Cliente só depois do negócio fechado | [HubSpot](https://knowledge.hubspot.com/records/use-lifecycle-stages) | cliente nasce no primeiro pagamento |
| O assinante pode contar só do primeiro pagamento em diante | [Stripe](https://docs.stripe.com/billing/subscriptions/analytics/glossary) | é a regra do Jean |
| Em atraso ainda conta na receita mensal; teste grátis, não | [Stripe](https://docs.stripe.com/billing/subscriptions/analytics/glossary) | igual |
| Motivo da perda numa lista definida pela empresa | [Pipedrive](https://support.pipedrive.com/en/article/lost-reasons) | lista fechada de motivos |
| Sinal no negócio parado há dias demais na etapa | [Pipedrive](https://support.pipedrive.com/hc/en-us/articles/206760949-The-Rotting-Feature) | a próxima ação vencida |
| Previsão: o valor de cada negócio vezes a chance de fechar | [ChartMogul](https://help.chartmogul.com/hc/en-us/articles/6554366197532) | "O mais provável" |
| Novo, aumento, redução, perda e volta separados | [ChartMogul](https://help.chartmogul.com/hc/en-us/articles/4416682609426) | "Este mês" |
| Sistemas separados fazem a receita ser contada em dobro | [Stripe](https://stripe.com/en-br/resources/more/saas-revenue-forecasting) | uma função só, uma clínica uma vez |

## 3. Cliente é só quem já paga (DEC-458)

**A regra, numa função só (`rx_relacao`):** é cliente a clínica que conta nos totais (`rx_clinica_nos_totais`), já teve
ao menos uma mensalidade confirmada (`cliente_desde`, data nova no cadastro) e cujo contrato não terminou. O resto é lead.

| Caso | É | Onde aparece | Entra na receita de hoje |
| --- | --- | --- | --- |
| Cadastro parado, teste grátis, teste encerrado | lead | Leads | não |
| Escolheu o plano ou recebeu a cobrança, sem pagar | lead | Leads › Fechando | não |
| Pagou um valor diferente do esperado (o 30 manda conferir) | lead | Leads › Fechando, para o Jean | não |
| Pagou só a Implantação completa | lead | Leads › Fechando | não: é paga uma vez só |
| Primeira mensalidade confirmada no Asaas (cartão, Pix ou boleto) | cliente | Clientes | sim |
| Pix combinado fora do Asaas | cliente, com o contrato valendo: o combinado basta (DEC-483) | Clientes | sim |
| "Recebi em dinheiro" pela Central | cliente | Clientes | sim |
| Pagou e ainda está em implantação | cliente | Clientes | sim |
| Mês grátis por indicação ou desconto do mês | cliente | Clientes | sim, pelo valor do contrato |
| Em atraso | cliente | Clientes, "Em atraso" | sim |
| Pausada a pedido (cláusula 8.4) | cliente | Clientes, "Pausada" | **sim: ela paga; hoje some da conta** |
| Suspensa | cliente | Clientes, "Suspensa" | não; à parte |
| Congelada | cliente | Clientes, "Congelada" | não; à parte |
| Cancelamento marcado | cliente até o dia | Clientes, "Sai em dd/mm" | sim, até o dia |
| Cancelada que já pagou | lead | Leads › Perdidos, "Cancelou" | não |
| Primeira mensalidade estornada por inteiro, sem outra paga | lead | Leads › Fechando, para o Jean | não |
| Contratada no ar sem nenhum pagamento | lead | Leads › Fechando, para o Jean | **não; hoje entra** |
| Clínica interna, a CLI-000 e a de teste da cobrança | nenhum dos dois | Clientes › Clínicas de teste | não |
| Dados apagados | nenhum dos dois | Clientes › Dados apagados | não |

- **`cliente_desde`** é gravada por gatilho quando a mensalidade é confirmada. A última linha paga hoje
  (`asaas_ultimo_pagamento`) não serve sozinha: o estorno não a limpa. O 30 passa a tratar `PAYMENT_REFUNDED`, que hoje
  ele ignora.
- **A ficha é uma só.** O endereço `#clientes/CLI-…` continua valendo em e-mail e aviso. O menu marca Leads ou Clientes
  conforme a relação, e o "‹ Voltar" leva à seção certa. Estender o teste, liberar uma função, congelar e as outras ações
  ficam onde estão, em Ações.
- **A ficha ganha a aba Acompanhamento**, a primeira do lead: a próxima ação e o que aconteceu. No cliente, ela mostra o
  histórico dele com a Maria e não é a primeira.

## 4. O fluxo

**Quem usa:** o Jean, no celular e no iPad, e a Maria, pela API. **O que o Jean precisa, nesta ordem:** o que espera por
ele; em que ponto está cada pessoa; o que já aconteceu com ela; quanto isso pode render.

```mermaid
flowchart TD
  S["Veio sozinha: site, chat, cadastro,<br/>teste ao vivo, indicação, escreveu primeiro"] --> CH["Vieram até nós"]
  P["A Maria escreveu primeiro"] --> PR["Procurados pela Maria"]
  PR -->|"a pessoa respondeu"| CO["Em conversa"]
  CH -->|"a pessoa respondeu"| CO
  CO -->|"criou a conta"| T["Em teste"]
  CH -->|"criou a conta"| T
  T -->|"escolheu o plano"| F["Fechando"]
  CO -->|"o Jean mandou a proposta"| F
  F -->|"primeira mensalidade confirmada"| CL(["Cliente"])
  PR & CH & CO & T & F -->|"não quis, não respondeu, caro..."| X["Perdidos, com o motivo"]
  X -->|"voltou a escrever ou ao site"| CO
  CL -->|"cancelou"| X
  X -->|"pediu para não chamar"| Z["Os dados saem dos dois lados"]
```

### As etapas

A pessoa está sempre em uma só. Vale a primeira que for verdade, nesta ordem:

| Código | Na tela | O fato |
| --- | --- | --- |
| `perdido` | Perdidos | encerrado com motivo, sem nada novo da pessoa depois |
| `fechando` | Fechando | escolheu o plano ou tem cobrança, sem pagamento; ou o Jean marcou a proposta |
| `teste` | Em teste | tem conta no teste; até 15 dias depois do fim dele |
| `conversa` | Em conversa | a pessoa respondeu à Maria ou ao Jean |
| `chegou` | Vieram até nós | veio sozinha e ainda não há conversa |
| `procurado` | Procurados pela Maria | a Maria escreveu primeiro e não houve resposta |

- **"Teste acaba amanhã" e "2 de 3 tentativas" são sinais na linha, não etapas.** Como etapa, a pessoa em teste que não
  responde estaria em duas.
- **Quantas tentativas:** a regra é da Maria, que manda `tentativa` e `tentativas_max`. Quando ela diz que acabaram, a
  RXSync marca perdido, "Não respondeu". A RXSync não guarda o número.
- **A temperatura** ajuda a ordenar e não depende só da etapa. **Quente:** veio sozinha, está em teste ou fechando, ou
  pediu preço ou link. **Morno:** foi procurada e respondeu. **Frio:** foi procurada e não respondeu, ou só um robô
  respondeu.

### O que o Jean muda à mão

A próxima ação (o quê, quem e quando), quem cuida, a proposta enviada, o plano provável, uma nota curta, perdido com o
motivo e reabrir. O preço combinado não: ele vem da Maria (`crm.preco`), e a tela só o mostra. **O fato vence a mão:** quem paga vira cliente mesmo marcado como perdido, e
ninguém volta para antes de "Em teste" com o teste valendo.

### A próxima ação

Todo lead aberto tem uma. É dela que sai o acompanhamento da Maria.

```mermaid
sequenceDiagram
  participant P as Pessoa
  participant M as Maria
  participant R as RXSync (o CRM)
  participant J as Jean, na Central
  M->>P: escreve
  M->>R: crm.atividade: escreveu, e a próxima ação com a data
  J->>R: muda a data, ou "Eu cuido"
  R->>M: crm.mudou: o retrato novo
  M->>R: agenda: o que vence hoje e é meu?
  R-->>M: a ação, com o número dela
  Note over M: confere as travas dela: pausa, horário,<br/>recesso, "pare", limite do dia
  alt pode
    M->>P: escreve, uma vez por ação
    M->>R: crm.atividade: ação feita, e a próxima
  else não pode
    M->>R: crm.adiada, com o motivo
  end
```

- **Estar na agenda não é licença para escrever.** A Maria aplica todas as travas dela antes. Com a prospecção pausada, a
  ação aparece na Central como "Parado: a prospecção está pausada". Nada deste desenho solta a pausa.
- **Ação do Jean nunca vai para ela.** Quando ele toca em "Eu cuido", ela só responde a quem escrever.
- **Sem próxima ação, ou vencida há mais de 1 dia:** aparece em "Para fazer" do Jean.
- **Quem veio sozinho e não teve conversa em 10 minutos** também.

## 5. Quem entra no CRM

**Entra toda pessoa com quem a Maria trocou ao menos uma mensagem pela RXSync:** a que ela procurou, respondendo ou não;
a que veio pelo site; a que foi indicada; a secretária que passou o contato, ligada ao contato que ela passou.

| Fica fora | Por quê |
| --- | --- |
| O número do Jean e a lista "Números que ela não responde" | não são leads |
| O papel de secretária do Jean e os orçamentos | é pessoal dele |
| A AVX | outra empresa; nunca passa pela RXSync |
| Grupos e testes nossos (a marca "não conta") | não são pessoas a vender |
| Quem ela só pesquisou e não procurou (20 contatos hoje) | sem contato, não há por que guardar aqui; entra na primeira mensagem |
| Quem pediu para parar ou foi esquecido | os dados saem |

**O cliente que paga** continua em Clientes, com o histórico dele com a Maria na aba Acompanhamento.

**Duas pessoas da mesma clínica** são duas linhas e uma clínica. A segunda leva `junto_de`, com o código da primeira, e a
conta do dinheiro usa só a primeira. Sem isso, a secretária dobraria a previsão.

## 6. Quem é a fonte da verdade de cada campo (DEC-459)

Uma lista só: **o CRM dos contatos da RXSync é o da RXSync.** O da Maria continua inteiro para a AVX e para o Jean; para
a RXSync, ela guarda só um retrato do que a RXSync respondeu, com o número da versão, para trabalhar sem perguntar a cada
mensagem. Ela nunca muda o retrato por conta própria.

| Campo | Fonte da verdade | O outro lado |
| --- | --- | --- |
| Lead ou cliente, etapa, temperatura | RXSync, calculado | a Maria lê o código |
| Conta, teste, plano, pagamento | RXSync (`cadastro`, Asaas) | a Maria lê |
| Nome, clínica, telefone, origem | RXSync, depois do primeiro registro; quem conheceu a pessoa manda | retrato |
| Quem cuida, próxima ação, data | RXSync; os dois escrevem pela API e vale a versão mais nova | retrato |
| Motivo da perda | RXSync; a Maria informa, o Jean pode corrigir | retrato |
| Preço combinado com o Jean | Maria (`crm.preco`), a quem ele diz o preço | a RXSync mostra e usa na previsão, e não deixa mudar |
| O texto da conversa | Maria | nunca vai à RXSync |
| Tentativas, horário, ritmo, travas, pausa | Maria | a RXSync só mostra |
| "Pare" e "esquecer" | quem recebeu o pedido; vale nos dois na hora | bloqueio nos dois |

**Se a RXSync cair:** a Maria continua respondendo a quem escreve e guarda os avisos na fila. O que é por iniciativa dela
espera, porque sem confirmar o estado ela poderia contradizer o Jean.

**Conferência diária:** a Maria pede a lista de códigos e versões e compara. Diferença vira falha na Central.

### Os dados (na RXSync)

- **`crm_leads`**, uma linha por pessoa: `codigo` (`LEAD-000123`), telefone (único pela `rx_lead_chave`), nome, clínica,
  e-mail, cidade, especialidade, `origem`, `origem_detalhe`, `base_legal`, `veio_sozinha`, `junto_de`, `cliente_id`,
  `dono`, `acao_id`, `acao`, `acao_em`, `acao_parada_por`, `tentativa`, `tentativas_max`, `proposta_em`,
  `plano_provavel`, `preco_combinado`, `perdido_em`, `motivo`, `ultima_atividade_em`, `apagar_em`, `versao`.
- **`crm_atividades`**, o que aconteceu: `evento_id` único, o lead, a hora, quem (`maria`, `pessoa`, `jean`, `sistema`),
  o tipo e o assunto, os dois de lista fechada. Só a nota do Jean é texto livre, até 500 letras.
- **`crm_etapas_peso`**: a chance de cada etapa e de onde veio o número.
- **`receita_movimentos`**: o que entrou e saiu da receita mensal, por dia.
- As fontes do site continuam como estão, sem gatilho: a rodada do 44, a cada 5 minutos, e a abertura da tela põem o
  `crm_leads` igual a elas (DEC-485). A `leads_marcas` e a `rx_leads_funil`
  saem num SQL de limpeza, depois que nada as usar.

## 7. O contrato da API

Cada lado só com o seu código. O contrato é o `docs/api/rxsync-maria.v1.json`. Os códigos de etapa,
relação e motivo são os da seção 4; quem recebe um valor desconhecido não adivinha, não escreve e avisa.

| Quem chama | Porta | Para quê |
| --- | --- | --- |
| Maria → RXSync | `POST /webhook/maria/crm` (workflow 42, chave de escrita) | registrar a pessoa e o que aconteceu |
| Maria → RXSync | `POST /webhook/maria/crm/agenda` (workflow 43, chave de leitura) | as ações do dia e a conferência |
| Maria → RXSync | `POST /webhook/maria/saida` (o 46, já existe) | "pare" e "esquecer"; passa a aceitar o código `LEAD-` |
| Maria → RXSync | `POST /webhook/maria/estado` (o 49, já existe) | ganha `relacao` e `etapa_codigo`, só somando |
| RXSync → Maria | `POST /webhook/api/v1/eventos` (a fila do 44, já existe) | `crm.mudou` e `crm.saiu` |

**Registrar a pessoa (`crm.contato`):** o único com telefone e nome. Quem já existe é achado pelo telefone ou pela
`ref_externa`, e volta o mesmo código.

```json
{ "versao": 1, "tipo": "crm.contato", "evento_id": "uuid", "ocorrido_em": "2026-12-17T10:40:00-03:00",
  "pessoa": { "telefone": "5500900000101", "nome": "Irene", "clinica": "Psicologia Rio Manso", "cidade": "Vila Exemplo", "especialidade": "psicologia" },
  "dados": { "origem": "procurada", "origem_detalhe": "google", "base_legal": "legitimo_interesse", "ref_externa": null, "junto_de": null, "carga": false } }
```

Resposta: `{ "recebido": true, "lead": "LEAD-000123", "novo": true, "retrato": { … } }`. A `origem` é `procurada`,
`site`, `chat`, `cadastro`, `teste_ao_vivo`, `demonstracao`, `indicacao` ou `escreveu_primeiro`.

**O que aconteceu (`crm.atividade`):** só o código, sem dado pessoal.

```json
{ "versao": 1, "tipo": "crm.atividade", "evento_id": "uuid", "ocorrido_em": "2026-12-21T09:12:00-03:00", "lead": "LEAD-000123",
  "dados": { "quem": "maria", "o_que": "escreveu", "assunto": "retorno", "tentativa": 1, "tentativas_max": 2, "acao_feita": 4811,
             "proxima": { "acao": "retorno", "dono": "maria", "em": "2026-12-28" }, "versao_lida": 7 } }
```

- `o_que`: `escreveu`, `respondeu`, `so_robo`, `passou_ao_jean`, `fim_das_tentativas`, `sem_interesse`, `agora_nao`.
- `assunto`: `abertura`, `retorno`, `duvida`, `preco`, `link`, `teste`, `configuracao`, `fim_do_teste`, `outro`.
- `proxima.acao`: `abrir`, `responder`, `retorno`, `mandar_link`, `ajudar_a_configurar`, `voltar_a_falar`,
  `conferir_pagamento`, `ligar`, `outra`.
- `motivo` acompanha o `sem_interesse`: um dos códigos de motivo da perda.
- **`crm.adiada`:** `lead`, `acao_id` e o motivo (`prospeccao_pausada`, `fora_do_horario`, `recesso`, `limite_do_dia`,
  `segurada`, `parar_tudo`, `numero_da_assistente`).

**A agenda:** `{ "tipo": "agenda", "ate": "2026-12-23" }` devolve as ações do dono `maria` que venceram, até 50 por vez:
`acao_id`, `lead`, `acao`, `em` e o retrato. `{ "tipo": "conferir" }` devolve só os códigos e as versões.

**O retrato** (`crm.mudou` e as respostas) vai inteiro, nunca só a diferença: `lead`, `versao`, `relacao`,
`etapa_codigo`, `motivo_codigo`, `temperatura`, `dono`, `acao_id`, `acao`, `acao_em`, `teste_fim`, `preco_combinado` e
`cliente_id`. A Maria só aceita versão maior que a que tem, então a ordem de chegada não importa.

| Resposta | Quando | O que quem chamou faz |
| --- | --- | --- |
| 202 | gravado | segue |
| 200 | o mesmo `evento_id` com o mesmo conteúdo | segue: já estava |
| 400 | campo a mais, a menos ou inválido | não repete; abre falha |
| 401 | chave | para e abre falha |
| 404 | lead que não existe | manda o `crm.contato` e repete uma vez |
| 409 `evento_id_repetido` | o mesmo id com outro conteúdo | não repete; abre falha |
| 409 `versao_velha` | o Jean mudou depois do que ela leu | o que aconteceu fica gravado; a próxima ação, não: vale a do retrato que volta junto |
| 410 | a pessoa pediu para sair ou foi esquecida | apaga o que tem e nunca mais manda |
| 429, 503 ou sem resposta | limite, desligado ou fora do ar | repete com espera dobrada, por 7 dias; depois, falha |

- **Uma ação, uma mensagem:** a Maria guarda o `acao_id` como único. Agenda repetida ou resposta perdida não gera duas.
- **Limites:** 120 por minuto na escrita e 60 na leitura. Os workflows não guardam execuções, e o registro nunca leva
  telefone, nome ou o corpo.
- **Chaves de ligar:** `crm_maria` (tudo) e `crm_procurados` (quem ela procurou), na RXSync; um touch point na Maria.
  Nasceram desligadas; as da RXSync ligam com a Política v43 (`sql/276`, DEC-487).
- **O 48 continua** até o lado da Maria trocar, e sai depois com a `maria_lead_eventos`.

### A carga de quem já existe

Pela API, nunca por SQL copiado de um banco para o outro. A Maria reenvia os 85 contatos com `carga: true`, a data
verdadeira e as datas das mensagens, no limite de 60 por minuto. Com `carga`, não sai e-mail nem aviso ao Jean, e nenhuma
ação nasce vencida: a próxima ação é a que ela já tinha marcada, ou "ver com o Jean". Pode rodar de novo sem duplicar. A
conferência no fim compara os totais dos dois lados.

## 8. A proteção de dados

- **A Política v43 (DEC-487)** volta a dizer que a RXSync procura clínicas; a parte da prospecção tinha saído na v26. Com ela no
  ar, ligam no mesmo SQL (`sql/276`) a API com a Maria (`crm_maria`) e os contatos procurados
  (`crm_procurados`). A tela (`tela_leads_crm`), que só mostra o que a RXSync já guarda, não depende disso.
- **Só o necessário:** nome, clínica, telefone, cidade, especialidade, a origem e o andamento. Nunca o texto da conversa,
  os fatos pesquisados sobre a clínica nem dado de paciente.
- **Prazo:** 6 meses depois do último contato, a mesma regra da Maria. O pedido, o teste ao vivo, o chat e o cadastro
  seguem os prazos que a Política já dá.
- **"Pare" e "esquecer":** valem dos dois lados, por onde quer que a pessoa peça.

| | "Pare" ou "Não chamar" | "Esquecer" |
| --- | --- | --- |
| `crm_leads` e `crm_atividades` | apagados na hora | apagados na hora |
| Telefone, nome, e-mail e dúvida nas fontes do site | apagados na hora | apagados na hora |
| O que fica | só o código que não permite ler o número, para não escrever de novo, e um número na contagem de perdidos | o mesmo |
| Quem tem contrato | continua cliente; só param as mensagens da Maria | o contrato segue as regras dele |

- **No código:** a operação nova no [registro](../lgpd/controladora.md) e o teste de balanceamento, ao lado do
  [da Maria](../lgpd/lead-maria-balanceamento.md).

**O texto da Política v43 (DEC-487):**

> A RXSync pode procurar uma clínica pelo WhatsApp, no número comercial que ela publicou no Google ou que alguém
> indicou. Para isso, guardamos o nome da clínica e de quem responde, o número, a cidade, a especialidade e o andamento
> do contato: quando escrevemos, se houve resposta e quando voltaremos a falar, e as anotações da nossa equipe sobre
> esse contato. A base legal é o legítimo interesse (art. 7º, IX). Apagamos esses dados 6 meses depois do último contato. Para não receber mais, basta responder "pare":
> apagamos na hora e guardamos só um código que não permite ler o número, para não escrever de novo.

## 9. O Financeiro e a previsão (DEC-460)

| Na tela | A conta |
| --- | --- |
| Entra por mês hoje | a soma das mensalidades dos clientes que contam (seção 3); o anual à vista vale 1/12 |
| Se todos os leads fecharem | o de hoje + a mensalidade de cada clínica com lead aberto |
| O mais provável | o de hoje + a mensalidade de cada uma × a chance da etapa |
| Este mês | cliente novo, voltou, aumentou, diminuiu, saiu |

- **O plano de cada lead**, na ordem: o preço combinado com o Jean; o plano que ele marcou; o plano escolhido na conta ou
  no cadastro; o plano de interesse do pedido; sem nada disso, o **Essencial mensal**. O teste roda com o Gestão, mas isso
  não quer dizer que a clínica vá contratar o Gestão. O preço vem sempre da `rx_preco_oficial`.
- **Enterprise sem valor combinado:** conta como clínica, fica fora da soma e a tela diz "1 sem preço".
- **Sem contar em dobro:** a clínica é cliente ou lead, nunca os dois; duas pessoas da mesma clínica valem uma; a
  Implantação completa fica fora; o "Se todos fecharem" já inclui o de hoje, e a tela mostra as duas parcelas da soma.
- **As chances:** procurado 1%, chegou 5%, conversa 10%, teste 18%, fechando 60%. Só a do teste tem referência: 18,2% dos
  testes sem cartão viram pagantes, no dado da First Page Sage [citado pela Crazy
  Egg](https://www.crazyegg.com/blog/free-to-paid-conversion-rate/). As outras são estimativa nossa, e a tela diz isso.
  Quando a etapa tiver 30 leads encerrados em 12 meses, vale a taxa real dela.
- **Uma conta só** (`rx_central_pagante` e `rx_receita_da_clinica`, `sql/272`) para o Hoje, o Financeiro, Métricas, a foto do dia e o resumo do 31.

## 10. O encaixe e as fotos

**A árvore, só o que muda:**

| Antes | Depois |
| --- | --- |
| Leads › Sem resposta, Em conversa, Em teste, Contratou, Encerrados | Leads › **Para fazer**, **Funil** (as 5 etapas, cada uma com a lista), **Perdidos** |
| Lead › "Já respondi", "Encerrar o lead" | Lead › **Próxima ação** ("Mudar", "Eu cuido", "Feito"), **"Marcar como perdido"** |
| Clientes › Todas, No ar, Em teste, Implantação, Suspensas, Congeladas, Canceladas e excluídas, Clínicas de teste | Clientes › **Todos, Atraso, Pausadas, Suspensas, Congeladas**, Clínicas de teste, Dados apagados (só os que têm alguém) |
| Ficha › Visão geral, Cobrança, Plano e recursos, Cadastro, Histórico | a mesma, com **Acompanhamento** |
| Financeiro › Receita do mês, Pagantes, Em teste, Em implantação | Financeiro › **Entra por mês hoje**, **Se todos os leads fecharem**, **O mais provável**, **Este mês**; Indicações, o gráfico, atrasos e cancelamentos ficam |
| Hoje › "N leads sem resposta" | Hoje › **"N leads esperam você"** |

**Toques no celular:** ver o que espera por mim, 1. Abrir a pessoa, 2. Falar com ela, 2. Mudar a próxima ação, 4 (Leads,
a pessoa, "Mudar", "Salvar"). Uma etapa do funil, 3. A previsão, 2 (Mais, Financeiro); a conta aberta, 3.

**Moldes:** B em Para fazer, Funil e Perdidos; C na pessoa e na ficha; G no Financeiro; H nas folhas. **Confirmação:**
"Feito" e "Eu cuido", 0, com "Desfazer"; "Salvar", 1; "Marcar como perdido", 1; "Pediu para não chamar", 2, porque apaga.

| Tela | 390 px | 1024 px |
| --- | --- | --- |
| P1 · Leads › Para fazer | [foto](fotos/leads-crm/p1-390.webp) | [foto](fotos/leads-crm/p1-1024.webp) |
| P2 · Leads › Funil | [foto](fotos/leads-crm/p2-390.webp) | [foto](fotos/leads-crm/p2-1024.webp) |
| P3 · Leads › Funil › Em conversa | [foto](fotos/leads-crm/p3-390.webp) | [foto](fotos/leads-crm/p3-1024.webp) |
| P4 · A pessoa que a Maria procurou | [foto](fotos/leads-crm/p4-390.webp) | [foto](fotos/leads-crm/p4-1024.webp) |
| P5 · A ficha da clínica em teste | [foto](fotos/leads-crm/p5-390.webp) | [foto](fotos/leads-crm/p5-1024.webp) |
| P6 · Mudar a próxima ação | [foto](fotos/leads-crm/p6-390.webp) | [foto](fotos/leads-crm/p6-1024.webp) |
| P7 · Marcar como perdido | [foto](fotos/leads-crm/p7-390.webp) | [foto](fotos/leads-crm/p7-1024.webp) |
| P8 · Clientes | [foto](fotos/leads-crm/p8-390.webp) | [foto](fotos/leads-crm/p8-1024.webp) |
| P9 · Financeiro | [foto](fotos/leads-crm/p9-390.webp) | [foto](fotos/leads-crm/p9-1024.webp) |
| P10 · A conta aberta | [foto](fotos/leads-crm/p10-390.webp) | [foto](fotos/leads-crm/p10-1024.webp) |
| P11 · Leads › Perdidos | [foto](fotos/leads-crm/p11-390.webp) | [foto](fotos/leads-crm/p11-1024.webp) |
| P12 · Ações na ficha do lead em teste | [foto](fotos/leads-crm/p12-390.webp) | [foto](fotos/leads-crm/p12-1024.webp) |
| P13 · Entra por mês hoje | [foto](fotos/leads-crm/p13-390.webp) | [foto](fotos/leads-crm/p13-1024.webp) |

## 11. Os PRs

Três frentes ao mesmo tempo, uma por repositório: nenhuma disputa arquivo com a outra. A do servidor são dois PRs em
sequência, para cada um caber em 1 hora.

| PR | Repositório | O que entrega | Arquivos |
| --- | --- | --- | --- |
| **1a** | `rxsync-sistema` | cliente é quem paga e a receita: `cliente_desde`, `rx_relacao`, `rx_receita_hoje`, os movimentos, o estorno | `sql/272` (a regra, a carga da data, a receita, Clientes e a foto do dia), o workflow 30, os testes do banco, `docs/mapa/financeiro.md` e `banco.md` |
| **1b**, depois do 1a | `rxsync-sistema` | o CRM, a API e o "pare" dos dois lados, tudo desligado | `sql/273` (tabelas, etapa, rodada, limpeza de 6 meses), `sql/274` (API, agenda, "pare"), `sql/275` (as telas e a previsão), os workflows 42 e 43 (novos), 04 (as ações novas na lista fechada), 44 e 46, `docs/api/rxsync-maria.v1.json`, `docs/lgpd/`, `docs/mapa/central.md`, `site.md`, `banco.md` e `funcionalidades.md` |
| **2** | `rxsync-website` | as telas, atrás da chave `tela_leads_crm` | `central/fonte/03_casca.js`, `04_hoje.js`, `05_clientes.js`, `06_telas.js`, `estilo.css`, `scripts/testes/apoio/central_simulado.mjs`, `central_telas.mjs`, `central_acoes.mjs`, `caminhos_validos.json`, e a `central/index.html` montada |
| **3** | `marialuisa-sistema` | o lado da Maria, desligado: manda, lê a agenda, guarda o retrato, a carga | um SQL novo, um workflow de envio e um de agenda, o 90 aceitando `crm.mudou` e `crm.saiu`, `docs/fluxo/crm.md` e `negocios.md`, travas e testes |

**A ordem de Merge:** 1a, 1b, 2, 3. O 2 e o 3 são escritos ao mesmo tempo que o 1, contra o contrato da seção 7 e o
servidor simulado. Depende também de o `relacao` e o `etapa_codigo` já estarem no estado e de a Maria os ler antes de
qualquer nome de etapa mudar.

**A ordem de ligar:** `tela_leads_crm`; a Política v43, com a `crm_maria` e a `crm_procurados` (`sql/276`); na
Maria, quem veio pelo site; na Maria, quem ela procurou e a carga; por último, a Maria passa a tirar o acompanhamento da agenda. Até esse passo, os retornos dela seguem como hoje, e os
dois jeitos nunca ficam ligados juntos.

**Depois de uma semana certa:** um PR tira o 48, a `maria_lead_eventos`, a `leads_marcas` e a `rx_leads_funil`.

**Como saber que deu certo:** o total de pessoas igual nos dois lados; nenhum lead aberto sem próxima ação; nenhuma ação
com duas mensagens; a receita de hoje igual à soma aberta na tela; e a clínica que paga hoje continua cliente, com o mesmo
valor, antes e depois do 1a.

## 12. Para o Jean

Só uma aprovação: o texto da Política v43 (seção 8). Sem ela, a tela dos leads funciona, e a Maria não lê nem escreve no
CRM.

## 13. Os dois quadros (DEC-496)

**Quem usa:** o Jean, e a Maria só pela API. **O que ele precisa, nesta ordem:** ver em que etapa cada clínica está; achar a que precisa dele;
abrir a ficha; mover, se quiser.

```mermaid
flowchart LR
  subgraph L["LEADS"]
    N["Novo"] --> C["Contatado"] --> V["Em conversa"] --> P["Proposta enviada"] --> K["Criou a conta"]
    U["Saiu do teste"]
  end
  subgraph Q["CLIENTES"]
    T["Em teste"] --> I["Implantação"] --> A["Ativos"] <--> D["Em atraso"]
  end
  K -->|"conectou o WhatsApp: os 7 dias começam"| T
  P -->|"contratou direto"| I
  L -->|"motivo"| X["Perdidos"]
  X -->|"voltou a escrever, ou reabriu"| L
  K -->|"apagou a conta"| U
  T -->|"apagou a conta, ou acabou sem contratar"| U
  U -->|"respondeu à Maria"| V
  U -->|"disse não, ou 30 dias"| X
  Q -->|"já pagou e saiu"| S["Saíram"]
```

| Coluna | Código | O fato |
| --- | --- | --- |
| Novo | `chegou` | veio sozinha, e a Maria ainda não escreveu |
| Contatado | `contatado` | a Maria escreveu, sem resposta de uma pessoa (robô não conta) |
| Em conversa | `conversa` | a pessoa respondeu, ou escreveu primeiro |
| Proposta enviada | `proposta` | a Maria mandou o preço ou o link do teste, ou há preço combinado |
| Criou a conta | `conta` | tem conta, e o WhatsApp ainda não conectou |
| Saiu do teste | `saiu_teste` | apagou a conta, ou o teste acabou, sem nunca ter pago (DEC-504) |
| Perdidos | `perdido` | encerrada, com o motivo |
| Em teste | `teste` | os 7 dias começaram; até o encerramento do teste (DEC-504) |
| Implantação | `implantacao` | escolheu o plano ou tem cobrança, e falta pagar ou entrar no ar |
| Ativos | `ativo` | paga e está no ar; também pausada, congelada ou com a saída marcada |
| Em atraso | `atraso` | mensalidade atrasada, ou suspensa |
| Saíram | `saiu` | já pagou alguma vez e saiu |

Em Clientes vale a primeira, nesta ordem: saiu, atraso, teste, implantação, ativo.

**A mão e o fato:** o que o Jean move vale por cima do que aconteceu antes, também para trás. Um fato novo, mais adiante, anda de novo. Conta, teste,
plano e pagamento são só do fato. Mover não muda a etapa da previsão.

**"Precisa de você"** é o `dono` jean com o motivo: `desconto_ou_pagamento`, `preco`, `quer_fechar`, `pergunta`, `excecao`, `interessado_quente`, `hostil`,
`lgpd`, `risco_de_bloqueio`, `retida`, `pediu_pessoa`, `retornos_acabaram`, `eu_quis` (ele pegou para si), `so_jean` (pediu para a Maria não escrever e voltou
pelo site) ou `outro`. "Resolvi" devolve à Maria sem ação e sem data.

**"Esfriando":** em Leads, 5 dias ou mais sem mensagem, com o próximo passo vencido ou sem ele. Quem está em pausa não conta.

**Atualizar sozinho:** a tela à vista pergunta a `crm_marca`. Igual, não faz nada; diferente, pede o `crm_quadro` com `sozinha`. Nenhuma das duas renova a
sessão: a aba esquecida sai em 30 minutos, como antes.

### Quem saiu do teste (DEC-504)

**A árvore:** antes, Operação › Clientes › Saíram; depois, Operação › Leads, na coluna "Saiu do teste". **Os toques:** antes, 2 (Clientes, "Saíram"), e só para quem
soubesse procurar; depois, 2 no celular (Leads, a aba "Saiu") e no iPad (Leads, o botão "Saiu do teste", que leva à coluna).

**O cartão diz, nesta ordem:** quem é; o próximo passo ("Perguntar o motivo", da Maria; "Esperar a resposta"; ou "Falar com a clínica", do Jean); o que houve e o dia; até onde chegou ("Só criou a conta",
"Preencheu o cadastro", "Parou no WhatsApp", "Ficou no ar"). A ficha repete isso em "Quem é" e em "O que aconteceu".

**O dado:** o cartão traz em `selos` um item com `codigo` (`apagou_conta`, `teste_acabou`, `cancelou`), `em`, `ate_onde` e, depois da pergunta, `perguntou`.
**A pergunta:** só a quem apagou a conta, uma vez, na próxima janela da Maria. Se o aviso saiu por e-mail (ela fora do ar), ela não pergunta, e o passo passa ao Jean. Com os outros, o passo é do Jean ("Falar com a clínica"), sem entrar em "Precisa de você".
**O prazo:** 15 dias depois da saída os dados da conta são apagados. O cartão sai e fica só a contagem em Perdidos, a não ser que a pessoa tenha voltado a conversar. Quem pediu para apagar tudo agora sai sempre.
**A volta:** o teste estendido leva o cartão de volta a Clientes. **A Lista** conta quem saiu do teste entre os abertos, como o Quadro.

### O contrato da tela

```json
{ "acao": "crm_quadro", "dados": { "quadro": "leads", "busca": "", "precisa": false, "esfriando": false, "ate": { "contatado": 40 } } }
```

```json
{ "ok": true, "dados": { "marca": "20261223-81234567",
  "contagem": { "abertos": 57, "precisa": 1, "esfriando": 4, "fora": 30 }, "valor": 17043, "valor_hoje": null,
  "colunas": [ { "codigo": "conversa", "total": 17, "valor": 5083, "mais": false, "cartoes": [
    { "lead": "LEAD-000123", "cliente_id": null, "versao": 7, "quadro": "leads", "coluna": "conversa", "clinica": "Clínica Exemplo", "pessoa": "Otto",
      "pessoas": 1, "especialidade": "odontologia", "acao": "retorno", "acao_em": "2026-12-26", "acao_parada_por": null, "parado_dias": 3,
      "esfriando": false, "valor": 299, "precisa_jean": null, "selos": [] } ] } ] } }
```

- **"Ver mais":** `"coluna": "contatado", "desde": 20`. **Fora do quadro:** `"coluna": "perdido"` ou `"saiu"`, com `motivo` para filtrar; volta `motivos`, e cada
  cartão ganha `motivo_codigo` e `fora_em`.
- **Os selos:** `teste_fim`, `teste_acabou`, `sai_em` e `congelada`, com `em` (a data); `suspensa`, `pausada`, `falta_pagar`, `falta_conectar`, `voltou`; e `parou`, com `onde` (`conta`, `cadastro`, `agenda`, `whatsapp` ou `codigo`, DEC-582).
- **O valor:** em quem paga, quanto entra na receita (a suspensa e a congelada valem 0); em quem não paga, quanto seria por mês; vazio no Enterprise sem preço.
  O `valor_hoje` é o do Financeiro, sem o filtro.
- **As mudanças:** `crm_mover` com `coluna`, `crm_resolvi`, `crm_perdido` e `crm_reabrir` pedem a `versao` e devolvem `registro_id` para o `desfazer`.
- **O Hoje:** `leads_precisam` e `clientes_precisam`, o mesmo número do filtro; `leads_esperam` soma quem chegou e ninguém respondeu em 10 minutos.
