# O chat da Maria no site, no lugar do Chatwoot (passo 15)

<!-- caminhos-antigos: começo (documento de trabalho: cita páginas e textos do site de 05/12/2026 e os da proposta, que só existem depois do código; DEC-208) -->

**O que é:** o fluxo, o encaixe, a pesquisa e a prancheta do chat da Maria no site da RXSync, o passo 15 do plano da
Maria (`docs/planos/maria-funcionaria.md` do `marialuisa-sistema`, seções 7.3, 8, 11.4, 14.2 e a tabela dos passos; ADR
0014 do documento Padrões da operação). O caminho é o do ADR 0004 (bloco v9, DEC-231): o fluxo e o encaixe (este documento), a
prancheta em HTML e, só com o ok do Jean, o código. **Para quem:** o Jean, que aprova pelas fotos e responde as questões
da seção 7, e a sessão que vai escrever o código depois.

**Estado:** o Jean aprovou todas as sugestões em 05/12/2026 ([DEC-266](../decisoes.md#dec-266), seção 7); o código
saiu pela seção 6: o `sql/125`, o workflow 45, o aviso do 44 e, no `rxsync`, a janela, a CSP e a Política v28 com o pedido
do chat. **Em 06/12/2026 o Jean mudou a janela e ligou o lado da RXSync** ([DEC-291](../decisoes.md#dec-291), seção 8):
o `sql/143` tirou a caixa e o `sql/144`, por último, depois de a Maria ler a base legal, pôs o `chat.iniciado` na
`maria_eventos`; a janela não mostra mais o nome nem "assistente virtual" (o título
é "RXSync", com "Atendimento automatizado"); saiu a caixa (a base legal é o pedido do titular); saiu o atalho para o chat
da equipe; e, fora do ar, a janela leva ao formulário de contato do site. As seções abaixo já estão no estado de depois
da DEC-291; o que era antes está na seção 8. **Em 07/12/2026, a fila parada ficou mais exigente para derrubar o
chat e a queda passou a avisar** ([DEC-293](../decisoes.md#dec-293), `sql/145`, seção 9). **Em 11/12/2026 saiu o passo 16** ([DEC-288](../decisoes.md#dec-288)): o
Chatwoot saiu do site (o chat da equipe, o `?suporte=1` pelo Chatwoot, o nó "Apagar chat do site" do 03), o
`?suporte=1` abre a janela do chat do site e a Política passou à v38 (`sql/187`); o Chatwoot fica só na `teste.html`. As
menções ao chat da equipe nas seções abaixo são do tempo antes do passo 16.

**A prancheta** (saiu do repositório do site quando o código ficou pronto): `_pranchetas/chat-maria.html` no `rxsync`. A pasta começa com "_", então o GitHub Pages não a publica
(o mesmo padrão da [prancheta do Reservio](reservio-telas.md)). As fotos são feitas pelo `scripts/fotos/prancheta_fotos.mjs`
de lá e estão em [`fotos/chat-maria/`](fotos/chat-maria/). Tudo nela é simulado: nada chama servidor, nada é guardado no
navegador; os nomes, os números e as conversas são inventados.

## 0. A proposta em 6 linhas

- **Um botão só**, no mesmo canto de hoje, em todas as páginas de venda e de cadastro do site. Ele abre a janela do chat,
  com o título "RXSync" e a linha "Atendimento automatizado" (o aviso de IA), sem o nome da Maria (DEC-291); a primeira
  mensagem diz que a resposta chega no WhatsApp.
- **A janela é uma entrada curta** (seção 7.3 do plano): a dúvida, o nome e o WhatsApp, sem caixa (DEC-291: a base legal
  é o pedido do titular; no lugar da caixa, "Vamos continuar pelo WhatsApp."). **A conversa de verdade é no WhatsApp**:
  o navegador nunca chama a Maria (ADR 0014, item 2).
- O site grava primeiro e avisa a Maria pela fila `maria_saida` e pelo workflow 44 (DEC-260), com o tipo
  `chat.iniciado`. Ela responde no WhatsApp em poucos minutos e avisa o Jean.
- **Fora do ar** (desligada, ou a fila parada: 2 pedidos esperando há mais de 10 minutos ou 1 há mais de 30, entre os
  das últimas 2 horas, DEC-293), a janela leva ao formulário de contato do site (DEC-291); a dúvida só
  vai à equipe quando o estado muda entre abrir e enviar.
- O Chatwoot fica só no `?suporte=1`, sem atalho na janela (DEC-291), até sair inteiro (DEC-288).
- **Sem cookie e sem nada no navegador**: a janela é código da RXSync, sem script de terceiro, e por isso cabe também
  no contratar, no onboarding e no conectar, onde hoje o chat abre numa aba nova.

## 1. O que existe hoje

| O quê | Onde | O que faz |
| --- | --- | --- |
| O botão do chat (64 px, redondo) e a dica "Dúvidas? Fale com a gente" | `assets/consentimento.js` e `assets/css/consentimento.css` do `rxsync-website` | carrega o widget do Chatwoot só no toque (DEC-112) |
| O widget do Chatwoot | `index.html` (dentro da página); `contratar.html`, `onboarding.html`, `conectar.html`, `assistente-whatsapp-clinica/` e `painel-da-clinica/` abrem `/?suporte=1` numa aba nova (`data-chat-fora`, DEC-152) | quem responde é uma pessoa, dentro do Chatwoot; a caixa "RXSync" não tem IA nem webhook (seção 14.2 do plano) |
| "Pergunte no chat." | o fim das Dúvidas da página inicial | abre o chat |
| `?suporte=1` | o link "Fale com o suporte" da `teste.html` (o chat de teste da clínica) | abre o chat na página inicial |
| A regra de segurança (CSP) | `scripts/montar/csp.mjs` (`CHAT_DENTRO`) | libera o script, a janela, a conexão ao vivo e as imagens do Chatwoot, e estilos livres, só na página inicial e na `teste.html` |
| O nó "Apagar chat do site" | workflow 03 | apaga as conversas da caixa do site no Chatwoot 180 dias depois da última mensagem (N-12, DEC-134) |
| A Política | `privacidade.html` (v28, do passo 11) | a linha "Conversa no chat do site", o prazo "Conversas do chat do site" (180 dias) e o cookie "Chat de atendimento (Chatwoot)" |

No lado da Maria (`marialuisa-sistema`), a API já aceita o `chat.iniciado` e o touch point `rxsync.chat` existe
(`sql/074`), mas **o trabalho do evento ainda não foi construído**: responder no WhatsApp tratando o evento como pedido da
pessoa (a trava 2 e a `ml.e_resposta`, seção 7.3 do plano) fica para um PR de lá, junto com este (seção 6.6).

## 2. O fluxo (sem visual)

**Quem usa:** o visitante do site (dono de clínica, secretária, gestor) com uma dúvida antes de contratar ou no meio do
cadastro; às vezes uma clínica cliente que chega pelo `?suporte=1`. **O que precisa resolver:** tirar a dúvida sem
preencher um formulário longo e sem esperar o horário comercial. **Lugar natural:** a página onde a dúvida aparece, sem
sair dela (hoje, no contratar, no onboarding e no conectar, o chat abre noutra aba). **Frequência:** uma vez por visita,
no máximo.

### 2.1 Do site à Maria

```mermaid
flowchart TD
  A[o visitante toca no botão do chat, em qualquer página do site] --> B[o site pergunta ao n8n da RXSync se a Maria está atendendo]
  B -- "sim" --> C[a janela abre: RXSync, Atendimento automatizado, e a primeira mensagem fixa: a resposta vai no WhatsApp]
  B -- "não, ou sem resposta em 5 segundos" --> R[a janela leva ao formulário de contato do site, seção 2.4]
  C --> D[o visitante toca numa sugestão ou escreve a dúvida e toca em Continuar]
  D --> E[a janela pede o nome e o WhatsApp e diz: Vamos continuar pelo WhatsApp.]
  E --> H[o site manda a dúvida, o nome, o WhatsApp, a página e a campanha ao n8n da RXSync]
  H -- "sem internet ou sem resposta" --> I[a janela diz que não enviou e oferece Tentar de novo; a dúvida e o contato continuam na janela]
  I --> H
  H --> J[(o n8n confere e grava: o pedido do chat com a base legal do pedido do titular, e o evento na maria_saida, na mesma transação)]
  J --> K[a janela confirma: vai responder no WhatsApp terminado em 0000, em poucos minutos]
  J --> L[o workflow 44 manda o chat.iniciado à Maria, com a chave da RXSync]
  L --> M[a Maria responde no WhatsApp, já com a resposta da dúvida]
  M --> N[aviso ao Jean: contato novo pelo chat, com a dúvida]
  M --> O[a conversa segue no WhatsApp, como as outras]
```

**O que a Maria recebe** (o envelope da seção 8.3 do plano, montado pela `maria_saida` da DEC-260):

```json
{
  "versao": 1,
  "evento_id": "0b7e1c2a-9d1f-4c55-8c1e-000000000000",
  "tipo": "chat.iniciado",
  "ocorrido_em": "2026-12-05T21:13:00-03:00",
  "ref_externa": "CHAT-000",
  "pessoa": { "nome": "Ana", "telefone": "5500900000000", "email": null },
  "empresa": { "nome": null },
  "origem": { "canal": "chat", "pagina": "/contratar.html", "referrer": "direto", "utm_source": null, "utm_medium": null, "utm_campaign": null },
  "consentimento": { "whatsapp": true, "base_legal": "pedido_do_titular", "texto_versao": "pedido-chat-2026-12-v1", "marcado_em": "2026-12-05T21:13:00-03:00" },
  "dados": { "duvida": "Preciso trocar de sistema? Hoje uso o Reservio na clínica" }
}
```

- `dados` leva só a `duvida`, como a tabela 8.4 do plano: **nenhum campo novo no contrato**. O pedido de uma pessoa é
  uma dúvida como as outras ("Quero falar com uma pessoa"), e a Maria segue o "Falar com uma pessoa da RXSync" do arquivo
  oficial (R-023).
- `ref_externa` é o código do pedido do chat (`CHAT-NNN`, seção 6.3), porque quem pergunta ainda não tem `CLI-NNN`.
- `consentimento` (DEC-291): sem caixa, `whatsapp: true` quer dizer que pode responder pelo WhatsApp, e `base_legal:
  pedido_do_titular` diz por quê (LGPD art. 7º, V): o contato serve só para responder ao pedido. O `texto_versao` é o da
  frase "Vamos continuar pelo WhatsApp." e o `marcado_em`, a hora do pedido. Os pedidos de antes, com a caixa, vão sem
  `base_legal` e com o `texto_versao` `2026-12-v1`.
- `origem.pagina` é só o caminho da página, sem a query (o `?t=` do onboarding nunca sai, como no Google Analytics).
- `origem.canal` é `chat`, ou `suporte` quando a janela abriu pelo "Fale com o suporte" da `teste.html` (o `?suporte=1`,
  DEC-344, `sql/188`): a Maria atende a clínica cliente como suporte, com o manual de clientes, e o que ela não souber vai ao
  Jean (marialuisa-sistema DEC-399).
- A dúvida vai à Maria marcada como texto de terceiro (seção 8.3 do plano); a IA dela recebe só o primeiro nome e a
  conversa (trava 81).

### 2.2 A Maria responde, e a pergunta que ela não sabe

Tudo isso acontece **no WhatsApp**, pelo fluxo de lá (seções 7.3 e 7.4 do plano):

- **Ela sabe** (a resposta está no `maria/conhecimento.md`): responde já com a resposta, no jeito do RXSync (até 2
  perguntas, uma por mensagem; o link de contratar quando a pessoa quer testar). Foto [W1](fotos/chat-maria/w1-390.webp).
- **Ela não sabe:** sai a espera curta da lista fixa ("vou confirmar isso e já te falo", `ml.espera_curta`, uma vez por
  dia por contato), e o Jean recebe o aviso com a frase da pessoa e o que decidir. A resposta dele sai depois do "pode";
  "pra todos" vira PR no arquivo oficial. Foto [W2](fotos/chat-maria/w2-390.webp).
- **"É um robô?"**: ela diz com clareza que é uma assistente virtual, uma IA, que trabalha para a RXSync, e segue
  (DEC-007 e DEC-033 do `marialuisa-sistema`). Foto [W3](fotos/chat-maria/w3-390.webp).
- **Fora do horário:** a resposta sai na hora, porque foi a pessoa que chamou (seção 7.3 do plano). A reunião com o
  Jean, quando a pessoa pede, é marcada na conversa.

### 2.3 Pedir uma pessoa

```mermaid
flowchart TD
  A[o visitante toca em Quero falar com uma pessoa, ou escreve isso] --> B[a janela responde com o texto fixo: avisa a equipe e pede para onde mandar]
  B --> C[o nome e o WhatsApp, como em 2.1]
  C --> D[(grava e manda o chat.iniciado, com a dúvida Quero falar com uma pessoa)]
  D --> E[no WhatsApp: a Maria oferece a conversa com a equipe, por vídeo ou ligação, e marca o horário]
  D --> F[aviso ao Jean: quer falar com você, com a frase]
```

A pessoa nunca fica sem caminho: a Maria combina pelo WhatsApp um horário com a equipe. O atalho "Prefere agora? Abrir o
chat da equipe" saiu (DEC-291). Foto [C6](fotos/chat-maria/c6-390.webp).

### 2.4 Sem internet e o atendimento fora do ar (o formulário de contato)

| Caso | Quem percebe | O que a pessoa vê | O que acontece por trás |
| --- | --- | --- | --- |
| O aparelho sem internet, ou o n8n da RXSync sem responder em 10 segundos | o navegador | "Não consegui enviar." com "Tentar de novo"; a dúvida e o contato continuam na janela ([C7](fotos/chat-maria/c7-390.webp)) | nada foi gravado; nada fica no aparelho depois de fechar a janela |
| O `chat.iniciado` fora da lista `maria_eventos` (desligado na RXSync), a URL ou a chave da Maria faltando, ou o estado sem resposta em 5 segundos | o n8n (ou o navegador, no tempo), quando a janela abre | enquanto pergunta, só "Abrindo o chat…", sem campo para escrever; depois, "**Para falar com a RXSync agora,** use o formulário de contato." e o botão "Abrir o formulário de contato", que fecha a janela e leva ao formulário de demonstração da página inicial: na própria página inicial, rola até ele; nas outras (com `data-chat-fora`), abre `/#contato` numa aba nova, para não perder o cadastro (DEC-291). Sem o "sim", a janela pergunta de novo a cada abertura | nada passa pelo 45: o formulário vai ao workflow 41, como sempre |
| A Maria fora do ar: a fila de `chat.iniciado` parada (DEC-293, `sql/145`): entre os pendentes na `maria_saida` criados nas últimas 2 horas, 2 ou mais esperando há mais de 10 minutos, ou 1 há mais de 30; os pendentes com mais de 2 horas não contam | o n8n, quando a janela abre, e o 44 | o formulário de contato, como acima, para quem abrir a janela depois disso | o 44 continua tentando entregar (até 7 dias, DEC-260); cada pedido que passou de 10 minutos também vai à Central (Vendas), para o Jean responder à mão se quiser; e, a cada hora em que o chat estiver fora por isso, o alarme do sistema (Alertas na Central e o e-mail de emergência, DEC-520) avisa quantos pedidos esperam e há quanto tempo, sem dado pessoal; o que a Maria receber depois ela responde com "desculpa a demora" |
| O touch point `rxsync.chat` desligado do lado da Maria | ninguém, no site | o site diz "enviado" e ninguém responde | **por isso a ordem de ligar (seção 2.6) liga a Maria antes da RXSync**, e desligar o chat é tirar o `chat.iniciado` da `maria_eventos` (o lado da RXSync), nunca só o touch point |

- **Antes do `sql/144`** (o último PR da ordem do Merge da DEC-291), o `chat.iniciado` ficava fora da lista e a janela
  mostrava sempre o formulário de contato: nenhum lead ficou sem caminho.
- **A IA de reserva não é fora do ar** (DEC-291): nenhuma das regras acima olha qual IA a Maria usa; com a Maria na
  IA de reserva, a API dela continua recebendo e a entrega continua.
- **O estado muda entre abrir e enviar** (a janela abriu no ar e o servidor decide `equipe` no envio): o pedido é
  gravado como antes (nunca se perde), vai à Central (Avisos, Vendas) e ao e-mail do Jean, e a janela diz "Enviado. Uma
  pessoa da RXSync responde no seu WhatsApp terminado em 0000, em horário comercial.

### 2.5 O fim, o que se guarda e por quanto tempo

- **No site, o fim** é a confirmação ([C5](fotos/chat-maria/c5-390.webp)): "Enviado. Vou responder no seu WhatsApp
  terminado em 0000, em poucos minutos. Pode fechar esta janela." com "Fechar" e "Enviar outra dúvida". Fechar devolve o
  foco ao botão do chat. Recarregar a página começa do zero: **o navegador não guarda nada** (nem cookie, nem
  `localStorage`, nem `sessionStorage` da conversa; só a dica "uma vez por visita" de hoje, na aba).
- **No WhatsApp, o fim** é o de qualquer conversa da Maria: a conversa fica parada; "pare" faz ela confirmar uma vez e
  nunca mais escrever, para nenhuma marca (trava 1 do `marialuisa-sistema`).

| Dado | Onde | Prazo | Base legal (Política v31) |
| --- | --- | --- | --- |
| A dúvida, o nome e o WhatsApp | o pedido do chat na RXSync | a dúvida e o nome saem quando a Maria recebe (ou, se forem à equipe, 30 dias depois); o telefone fica com a base legal | procedimentos preliminares a pedido do titular (art. 7º, V) |
| A base legal e a frase vista (DEC-291) | o pedido do chat na RXSync (`base_legal`, `base_legal_texto`) | 6 meses depois do pedido, o mesmo prazo das conversas da Maria (Q-CM-4) | procedimentos preliminares a pedido do titular (art. 7º, V); nos pedidos de antes, a prova da caixa, consentimento (art. 7º, I e art. 8º) |
| O corpo do evento | a `maria_saida` | sai quando entregue; a linha, 30 dias depois (DEC-260) | — |
| A conversa no WhatsApp | o banco da Maria | 6 meses depois da última mensagem; o "pare" fica para sempre, só como código (seção 11.1 do plano) | consentimento e procedimentos preliminares |
| A página e a campanha | o pedido do chat e o envelope | os mesmos prazos | legítimo interesse já descrito na Política v28 |

### 2.6 As 2 semanas com os dois (passo 15) e a saída do Chatwoot (passo 16)

```mermaid
flowchart LR
  P15[passo 15: o código do chat da Maria entra, com o chat.iniciado fora da maria_eventos] --> R[a janela abre na reserva; o Chatwoot a um toque]
  R --> T[a marca teste de ponta a ponta, do site à Maria]
  T --> L1[Jean liga o touch point rxsync.chat na Maria]
  L1 --> L2[sql/144 por PR, depois de a Maria ler a base legal: o chat.iniciado entra na maria_eventos]
  L2 --> D[2 semanas: um botão só, a Maria responde; o Chatwoot no Abrir o chat da equipe e no ?suporte=1]
  D --> C{o Jean está satisfeito?}
  C -- não --> V[volta: o chat.iniciado sai da maria_eventos; a janela volta à reserva no mesmo minuto]
  C -- sim --> P16[passo 16: o Chatwoot sai do site inteiro, com o ok do Jean]
```

- **Um botão só, nunca dois** (NN/g, guideline 1, seção 4): nas 2 semanas, o Chatwoot não tem botão próprio; fica no
  "Abrir o chat da equipe" da reserva e do pedido de uma pessoa, e no `?suporte=1` da `teste.html`.
- **Voltar é um SQL**: tirar o `chat.iniciado` da `maria_eventos` põe a janela na reserva no mesmo minuto; o site não
  muda.
- **No passo 16 (saiu em 11/12/2026, DEC-288)** saíram o Chatwoot do `consentimento.js`, a CSP da página inicial, os
  testes que simulavam o widget, o `rxChat.equipe()`, o nó "Apagar chat do site" do 03, a linha e o prazo da Política
  (na v38, não na v29) e o cookie do chat da equipe; o `?suporte=1` abre a janela da Maria; o "Fale com o suporte" da
  `teste.html` aponta para ela (Q-CM-6).

### 2.7 Os toques

| Do início até | Toques no celular | Frequência |
| --- | --- | --- |
| A janela aberta | 1 (o botão) | uma vez por visita |
| A dúvida enviada, com uma sugestão | 3: o botão, a sugestão, "Receber a resposta no WhatsApp" (mais digitar o nome e o WhatsApp; antes da DEC-291, 4, com a caixa) | uma vez |
| A dúvida enviada, escrita | 4: o botão, o campo, "Continuar", "Receber a resposta no WhatsApp" (mais digitar; antes, 5, com a caixa) | uma vez |
| O pedido de uma pessoa | 3, como a sugestão | raro |
| Fora do ar, até o formulário de contato | 2: o botão, "Abrir o formulário de contato" (o formulário de demonstração da página inicial, com o foco no primeiro campo) | raro |

O nome e o WhatsApp vêm preenchidos pelo celular (`autocomplete="name"` e `"tel"`), o que tira a maior parte da
digitação.

## 3. O encaixe

### 3.1 Onde o botão entra

| Página | Hoje | Depois (passo 15) |
| --- | --- | --- |
| `index.html` | o widget do Chatwoot dentro da página; "Pergunte no chat." nas Dúvidas | a janela da Maria; "Pergunte no chat." abre a janela; o widget só pelo "Abrir o chat da equipe" |
| `contratar.html`, `onboarding.html`, `conectar.html` | o botão abre `/?suporte=1` numa aba nova | a janela da Maria **na própria página** (sem script de terceiro, a CSP estrita não impede); o botão sobe quando há a ação fixa do passo (a regra `.acao-fixa-f` de hoje) |
| `assistente-whatsapp-clinica/`, `painel-da-clinica/` | o botão abre `/?suporte=1` numa aba nova | a janela da Maria na própria página |
| `teste.html` | o chat de teste da clínica (Chatwoot, outra caixa) e o "Fale com o suporte" | **não muda** no passo 15 (é o chat da própria clínica, não o da RXSync) |
| `privacidade.html`, `termos/`, `guias/`, `conta-excluir.html`, `404.html`, `painel/`, `central/` | sem chat | continuam sem chat (os guias não têm JavaScript, DEC-172; o painel e a Central têm o suporte deles) |

O lugar na tela é o de hoje: o canto de baixo, à direita, para quem já conhece o botão. No celular a janela ocupa a tela
inteira (folha); do iPad em diante, é uma janela no canto, e a página continua usável atrás.

### 3.2 Os nomes

- **"RXSync"** no título da janela, com a linha pequena "Atendimento automatizado" (o aviso de IA), sem o nome da Maria,
  sem o selo "IA" e sem "assistente virtual" (DEC-291; antes, "Maria", o selo "IA" e "Assistente virtual da RXSync ·
  responde no WhatsApp", Q-CM-1). A Política v31 não cita o nome no trecho do chat.
- **Nunca "Assistente" sozinho:** no dicionário (`docs/mapa/painel-novo.md`, seção 2), "Assistente" é a IA que atende os
  pacientes da clínica, e a página inicial tem o mini teste "Teste a assistente agora", com um chat de exemplo. A janela
  da Maria precisa ser diferente dele no nome (a Maria, a dúvida sobre a RXSync) e no lugar (o canto, nunca no meio da
  página).
- **"o chat da equipe"** para o Chatwoot, sem atalho na janela desde a DEC-291 (só o `?suporte=1`).
- No dicionário: **chat da Maria** (o nome interno da janela; para o visitante, o "chat do site", com o título
  "RXSync"), **pedido do chat** (o que a RXSync grava), **chat da equipe** (o Chatwoot, até a faxina dele).

### 3.3 Os textos de cada estado (UX writing)

O que está na janela é **texto fixo do site** (não é a IA escrevendo), no registro do site; o que chega no WhatsApp é
da Maria, no jeito dela.

| Estado | Texto |
| --- | --- |
| Botão (nome para leitor de tela) | "Tirar uma dúvida com a RXSync" |
| Dica, uma vez por visita | "Dúvidas? Fale com a gente" |
| Título | "RXSync" · embaixo, pequena: "Atendimento automatizado" |
| A conversa (nome para leitor de tela) | "Conversa com a RXSync" |
| Primeira mensagem | "Escreva sua dúvida aqui. A resposta chega no seu WhatsApp, em poucos minutos." |
| Sugestões | "Preciso trocar de sistema?" · "Como é o teste grátis?" · "Quanto custa?" · "Quero falar com uma pessoa" (as três primeiras são assuntos do arquivo oficial; a ordem pode mudar por página, seção 4.2) |
| Campo | rótulo "Sua dúvida"; botão "Continuar" (até 1.000 letras) |
| Pedir o contato | "Recebi. Para onde eu mando a resposta?" (neutra, serve para qualquer mensagem, até um "Oi", DEC-292) · "Seu nome" · "Seu WhatsApp, com DDD" · "Vamos continuar pelo WhatsApp." (no lugar da caixa, sem nada para marcar) · botão "Receber a resposta no WhatsApp" · "Para não receber mais, é só responder "pare" no WhatsApp." e o link da Política |
| WhatsApp inválido | "Confira o WhatsApp: o DDD e o número, só com números." |
| Enviado | "Enviado. Vou responder no seu WhatsApp terminado em 0000, em poucos minutos. Pode fechar esta janela." · "Fechar" · "Enviar outra dúvida" |
| Pedir uma pessoa | "Eu combino com você pelo WhatsApp um horário para conversar com a equipe da RXSync. Para onde eu mando?" · botão "Pedir o contato no WhatsApp" (a equipe, e não o nome do Jean, desde a DEC-507) |
| Sem internet | "Não consegui enviar. Confira a internet e toque em "Tentar de novo". Sua dúvida e o seu contato continuam aqui." · "Tentar de novo" |
| Fora do ar | "**Para falar com a RXSync agora,** use o formulário de contato." · botão "Abrir o formulário de contato" |
| Enviado, com a rota da equipe (o estado mudou no meio) | "Enviado. Uma pessoa da RXSync responde no seu WhatsApp terminado em 0000, em horário comercial." |
| Limite (seção 6.2) | "Recebemos várias mensagens deste WhatsApp agora há pouco. A conversa segue por lá." (DEC-292) |

Linguagem do CFM conferida: nada de "melhor", "garante", "100%" nem promessa de resultado; "em poucos minutos" e não "em
1 minuto", porque o 44 roda de minuto em minuto e a Maria responde depois (Q-CM-3).

### 3.4 A janela, controle por controle

- **Diálogo:** `role="dialog"` com o título como nome. No celular, modal (`aria-modal="true"`, o resto da página
  `inert`); do iPad em diante, não modal (a página continua usável), com "Esc" fechando nos dois. Ao abrir, o foco vai
  ao campo da dúvida; ao fechar, volta ao botão (WAI-ARIA APG, seção 4.3).
- **A conversa:** `role="log"` com nome ("Conversa com a RXSync"), que anuncia só o que entra de novo; a confirmação e os
  erros com `role="status"` ou `role="alert"`. Sem rolar sozinho para o fim quando a mensagem é longa (NN/g, guideline 7).
- **Formulário em uma coluna** (regra 18), um jeito de enviar (regra 19), **uma ação principal** por estado (regra 1); o
  pedido do chat da equipe é link, nunca um segundo botão principal.
- **Estado com cor, ícone e palavra** (regra 23): "Enviado" (verde e o visto), "Para falar com a RXSync agora" (atenção
  e o triângulo), "Não consegui enviar" (perigo e o círculo).
- **Celular:** a folha usa a altura visível (`100dvh`), e o campo focado não pode ficar escondido pelo teclado (WCAG
  2.4.11, seção 4.3); a ação fixa do contratar não cobre o botão.
- **Movimento:** abrir e fechar em até 200 ms (`--mov`), nada com "Reduzir movimento".

## 4. A pesquisa de design

Feita em 05/12/2026. Cada linha diz a fonte e a data. As de fornecedor estão marcadas.

### 4.1 Como os chats com IA de sites de SaaS se comportam (2025 e 2026)

| O que | Fonte (data) | O que isso muda aqui |
| --- | --- | --- |
| Uma entrada de chat só: dois chats lado a lado confundem | NN/g, "10 Guidelines for Designing Your Site's AI Chatbots", guideline 1 (24/04/2026) | nas 2 semanas, um botão; o Chatwoot só dentro da janela |
| O chat em todas as páginas, a conversa seguindo enquanto a pessoa navega | NN/g, guideline 2 (24/04/2026) | o botão em todas as páginas de venda e de cadastro, inclusive o contratar |
| A primeira mensagem diz o que o chat faz, curta, e se ajusta à página | NN/g, guideline 3 (24/04/2026) | a primeira mensagem diz quem é, que é IA e que a resposta vai no WhatsApp |
| Sugestões como botões, sem repetir as que a pessoa ignorou | NN/g, guideline 4 (24/04/2026) | as 4 sugestões; somem depois da primeira dúvida |
| Não rolar sozinho para o fim da resposta | NN/g, guideline 7 (24/04/2026) | a janela mostra o começo da mensagem nova |
| No pré-venda, a passagem para uma pessoa é também a captura do contato: a dúvida com o contato, e alguém responde | Indie Hackers, "Six ways an AI chatbot can embarrass your SaaS" ([sem data], visto em 05/12/2026; texto de fundador, não de estudo) | a dúvida e o WhatsApp juntos, e a resposta depois |
| O agente passa a conversa à pessoa com o contexto, para ninguém perguntar de novo | Wonderchat, "Compare B2B AI chatbot tools" ([sem data], visto em 05/12/2026; fornecedor) | o aviso ao Jean leva a frase da pessoa (seção 7.4 do plano) |
| O fluxo B2B: resposta com base, pergunta de seguimento, contato, reunião ou passagem; falha quando a base é fraca ou a regra da passagem não é clara | DocsBot, "Conversational marketing" ([sem data], visto em 05/12/2026; fornecedor) | o arquivo oficial (DEC-258) e a regra da reunião do "O jeito" |
| O selo "AI Agent" ao lado do nome em cada mensagem, ligado por padrão, e a apresentação como IA no começo; a passagem para a pessoa aparece na janela | Intercom, changelog "Let your customers know they're speaking with an AI Agent" (07/2025) e "Updates to the Messenger" (10/2025) | o selo "IA" no título e a primeira mensagem |

### 4.2 O aviso de que é uma IA

| O que | Fonte (data) | O que isso muda aqui |
| --- | --- | --- |
| A regra da Maria: não se anuncia como IA a cada mensagem, mas nunca nega; se perguntarem a sério, diz que é uma assistente virtual, uma IA | DEC-007 e DEC-033 do `marialuisa-sistema`; ADR 0014, item 9 | no site, o aviso fica no começo (o selo e a primeira mensagem); no WhatsApp, ela responde quando perguntam ([W3](fotos/chat-maria/w3-390.webp)) |
| Resolução CFM nº 2.454/2026: o "usuário externo" deve saber a categoria de risco; chatbot de informação geral e agendamento é baixo risco; vale para o médico e a instituição, não para o fornecedor | [pesquisa-design.md](pesquisa-design.md), seção 4.2 (a resolução é de 11/02/2026, DOU 27/02/2026, em vigor desde 26/08/2026); `saas-standards`, `orquestrador/fila/cadastro-progressivo-rxsync-pesquisa.md` | quem fala com a Maria no site é dono de clínica, não paciente; a resolução não obriga o chat, mas a RXSync vende para quem ela obriga, e o selo "IA" mostra na prática o que o site promete |
| UE, AI Act, art. 50(1): quem fala com uma IA deve saber, antes ou no começo da conversa, salvo quando é óbvio; um aviso no começo e um ícone de IA visível | Comissão Europeia, "Safer and more transparent AI" (02/08/2026); DLA Piper, "The EU's new guidelines on AI transparency" (10/08/2026); CMS, "EU AI Act transparency: real-world examples" ([sem data], visto em 05/12/2026) | não vale no Brasil, mas é o padrão de mercado mais claro: o aviso e o selo no começo |
| PL 2338/2023 (o marco da IA): aprovado no Senado em 12/2024, na Câmara desde 03/2025, sem votação até a última notícia encontrada | Senado Federal, página do PL 2338/2023 (vista em 05/12/2026); Congresso em Foco (05/2026) e Diário do Nordeste (08/2026) | nenhuma regra brasileira de chatbot em vigor fora do CFM e do CDC; o aviso no começo cobre o que vier |

### 4.3 Acessibilidade

| O que | Fonte (data) | O que isso muda aqui |
| --- | --- | --- |
| A conversa num `role="log"`, que é `aria-live="polite"` e anuncia só o que entra de novo; o log precisa de nome | MDN, "ARIA: log role" (vista em 05/12/2026); W3C, técnica WCAG ARIA23 (vista em 05/12/2026) | o log com "Conversa com a Maria" |
| `aria-live` nem sempre é o melhor; testar com leitor de tela, porque conversa longa anunciada inteira atrapalha | GOV.UK, "Patterns for accessible webchats" (09/12/2016) | só o que chega de novo é anunciado; a mensagem da pessoa não é lida de volta |
| O diálogo modal: o foco entra, "Esc" fecha, o foco volta a quem abriu | W3C, WAI-ARIA Authoring Practices, "Dialog (Modal) Pattern" (vista em 05/12/2026) | seção 3.4 |
| No celular, o leitor de tela continua lendo a página atrás do chat; esconder o resto com `inert` enquanto o chat está aberto | Salesforce, "Add Mobile Accessibility for Chat" (vista em 05/12/2026; fornecedor) | `inert` no celular |
| No iPhone, o teclado cobre a página sem encolher a janela; o `100dvh` e o `visualViewport` resolvem a maior parte, e há relatos de casos que nenhum resolve | WebKit Bugzilla, bug 230225 (aberto, visto em 05/12/2026); Chromium, "Intent to Ship: Android OSK resizes visual viewport" (blink-dev, 2022); relatos de desenvolvedores (DEV Community, [sem data]) | a folha em `100dvh`, o campo de envio embaixo e o teste no Safari (`NAVEGADOR=webkit`) com o teclado aberto |
| WCAG 2.2: 2.4.11 (foco não escondido), 2.5.8 (alvo de 24 px; o Âncora usa 44), 1.4.10 (sem rolar para o lado a 320 px) | [pesquisa-design.md](pesquisa-design.md), seção 3.1 (WCAG 2.2 de 12/12/2024) | conferido na prancheta a 360, 390, 820 e 1024 px (seção 5) |

### 4.4 O consentimento e a LGPD

| O que | Fonte (data) | O que isso muda aqui |
| --- | --- | --- |
| O opt-in do WhatsApp precisa dizer claramente o nome da empresa e que a pessoa aceita receber mensagens dela; desde 11/2024 pode ser geral, não só do WhatsApp | Meta, "Get opt-in for WhatsApp" (vista em 05/12/2026); CM.com, "WhatsApp updates opt-in and quality rating policy" ([sem data]) | a caixa da DEC-259 já diz "a RXSync" e "pelo WhatsApp" |
| Consentimento livre, informado e inequívoco, por escrito ou outro meio que mostre a vontade; quem trata prova; a caixa marcada por padrão não vale | LGPD, art. 5º, XII, e art. 8º, caput e § 2º (Lei 13.709/2018, texto do Planalto) | a caixa desmarcada no cadastro, no teste e no pedido de demonstração (DEC-259); no chat, sem caixa: a base é o pedido do titular (art. 7º, V, DEC-291), com a base e a frase vista gravadas (seção 2.5) |
| O que se coleta, para quê e por quanto tempo, antes de coletar | LGPD, art. 9º | o link da Política embaixo do botão de enviar; a Política v28 já diz o chat (seção 11.1 do plano) |
| Quem decide sobre o lead é a RXSync; a Maria é operadora | ANPD, Guia de Agentes de Tratamento, 2ª versão; `saas-standards`, `orquestrador/fila/maria-funcionaria-pesquisa.md` (04/12/2026) | a base legal de cada pedido (e, nos de antes, a prova da caixa) fica na RXSync, não só na Maria |
| 59% dos brasileiros não gostam de resposta automática | Agendor/Opinion Box, citado na pesquisa da Maria (04/12/2026) | o aviso honesto no começo e a pessoa a um toque, nunca escondida |

## 5. A prancheta e as fotos

Cada tela tem a foto a 390 px (`-390.png`) e a 820 px (`-820.png`). As telas W são o que chega no WhatsApp (fora do
site), para o Jean ver a conversa inteira; o texto delas é da Maria e aqui está escrito à mão só para mostrar.

- [C1](fotos/chat-maria/c1-390.webp) ([820](fotos/chat-maria/c1-820.webp)): fechado, o botão e a dica;
- [C2](fotos/chat-maria/c2-390.webp) ([820](fotos/chat-maria/c2-820.webp)): aberto, a primeira mensagem e as sugestões;
- [C3](fotos/chat-maria/c3-390.webp) ([820](fotos/chat-maria/c3-820.webp)): deixar o contato;
- [C4](fotos/chat-maria/c4-390.webp) ([820](fotos/chat-maria/c4-820.webp)): a caixa desmarcada (saiu na DEC-291; a foto é de antes);
- [C5](fotos/chat-maria/c5-390.webp) ([820](fotos/chat-maria/c5-820.webp)): enviado e o fim no site;
- [W1](fotos/chat-maria/w1-390.webp) ([820](fotos/chat-maria/w1-820.webp)): no WhatsApp, a Maria responde;
- [W2](fotos/chat-maria/w2-390.webp) ([820](fotos/chat-maria/w2-820.webp)): no WhatsApp, a pergunta que ela não sabe;
- [C6](fotos/chat-maria/c6-390.webp) ([820](fotos/chat-maria/c6-820.webp)): pedir uma pessoa;
- [W3](fotos/chat-maria/w3-390.webp) ([820](fotos/chat-maria/w3-820.webp)): no WhatsApp, a pessoa e o "é um robô?";
- [C7](fotos/chat-maria/c7-390.webp) ([820](fotos/chat-maria/c7-820.webp)): sem internet;
- [C8](fotos/chat-maria/c8-390.webp) ([820](fotos/chat-maria/c8-820.webp)): a Maria fora, a reserva.

Conferido em 05/12/2026, a 360, 390, 820 e 1024 px: nada rola para o lado, nenhum texto cortado, nenhuma letra abaixo
de 12 px, alvos de 44 px (fora o link da Política, dentro do texto, que a WCAG 2.5.8 aceita). Cores, tamanhos e pesos só
do `assets/ancora/tokens.css`; sombra só na janela que flutua; sem degradê. As fotos do escuro e a de 1024 px saem no PR
do código, com o site de verdade.

## 6. O que muda quando o código vier (sem o código)

Um par de PRs (o `rxsync-sistema` primeiro, depois o `rxsync`), mais um no `marialuisa-sistema`, na ordem da seção 2.6.

### 6.1 No site (`rxsync`)

- um arquivo novo `assets/chat-maria.js` (e o estilo em `assets/css/`), carregado pelo `consentimento.js` no lugar do
  widget; a janela, os estados da seção 3.3, o `role="log"`, o foco e o `inert`;
- o `consentimento.js`: o botão abre a janela da Maria; o Chatwoot só pelo `?suporte=1` (o "Abrir o chat da equipe" saiu
  na DEC-291), até o passo 16; o `data-chat-fora` fica nas páginas de cadastro e de venda: com ele, o "Abrir o
  formulário de contato" abre numa aba nova;
- o "Pergunte no chat." das Dúvidas abre a janela;
- a página e a campanha pelo `rxPagina()` de hoje (sem query; as UTMs da aba, como o cadastro da DEC-259);
- Google Analytics, só depois do "Aceitar": `abrir_chat` (já existe) e `enviar_chat`, sem a dúvida, o nome nem o
  telefone;
- os testes: um `site_chat.mjs` (a janela em cada página, a frase no lugar da caixa, o sem internet, o fora do ar com o
  formulário, o estado perguntado de novo, o limite, o foco e o "Esc",
  360 a 1024 px, Chrome e WebKit) com o servidor simulado; o `site_celular.mjs` e o `inicio_botoes_e_formularios.mjs` ajustados;
- o `sitemap.xml` não muda (nenhuma página nova).

### 6.2 No n8n (`rxsync-sistema`)

- um workflow novo **45 "Site - Chat da Maria"** (faixa 40 a 49, Site), com o webhook `chat-maria` e o cabeçalho de
  origem do site, como os outros:
  - **"estado"** (ao abrir a janela, sem dado): responde se a Maria está atendendo (o `chat.iniciado` na
    `maria_eventos` e a fila andando: desde a DEC-293, o chat só cai com 2 pedidos esperando há mais de 10 minutos ou
    1 há mais de 30, entre os das últimas 2 horas);
  - **"enviar"**: confere os campos (o nome até 80 letras, o WhatsApp com DDD, a dúvida até 1.000, o campo-isca vazio;
    sem caixa desde a DEC-291), o limite (até 3 pedidos por WhatsApp por hora, Q-CM-5) e chama a função que grava;
  - não guarda execuções (o corpo tem dado pessoal), como o 44;
- o **44** passa a avisar a Central do `chat.iniciado` não entregue em 10 minutos (Vendas, com a dúvida), além da
  desistência de 7 dias de hoje; desde a DEC-293, também avisa Alertas, uma vez por hora, quando o chat está fora pela
  fila parada;
- a Central: os pedidos do chat em Avisos (Vendas), como o pedido de demonstração (o mesmo bloco, com "chat" na origem);
- **no passo 16**, sai o nó "Apagar chat do site" do 03 (e a `chatwoot_token` deixa de ser lida por ele).

### 6.3 No SQL (`rxsync-sistema`)

- o próximo `sql/` livre: a tabela do pedido do chat (`chat_pedidos`: o código `CHAT-NNN`, a hora, a página, a campanha,
  o nome, o telefone só com dígitos, a dúvida, a base legal e a frase vista (o `sql/143`, DEC-291; nos pedidos de antes,
  o sim da caixa com a hora e o texto do servidor), a rota `maria` ou `equipe`, quando foi entregue), um comentário por
  coluna;
- a função `rx_chat_pedido_gravar(...)`, que grava o pedido e, com a rota `maria`, o `chat.iniciado` na `maria_saida` na
  mesma transação (o gatilho da DEC-260, como no cadastro);
- a função `rx_chat_estado()`, que o "estado" do 45 chama (refeita no `sql/145`, DEC-293, com o motivo só para o
  servidor), e a `rx_chat_queda_aviso()`, que o 44 chama para o alarme da queda;
- a limpeza pela `rx_limpeza_prazos` (o 03): a dúvida e o nome quando entregues (ou 30 dias na reserva); a linha inteira
  em 6 meses;
- a chave `maria_eventos` **não muda** neste SQL: o `chat.iniciado` entra num SQL próprio, o `sql/144` (DEC-291), o
  último da ordem do Merge, depois de a Maria ler a base legal (seção 2.6).

### 6.4 Na Política (`rxsync`)

- A **v28** (o passo 11, DEC-259) dizia que a dúvida do chat é respondida no WhatsApp, só com a caixa (até a v31, DEC-291), e os prazos das
  conversas com a Maria. O passo 15 acrescenta, numa **v28 a mais** (ou na mesma, se o passo 11 ainda não tiver entrado,
  Q-CM-4): o pedido do chat guardado pela RXSync (a dúvida até a Maria receber, a base legal por 6 meses) e "se a
  assistente estiver fora, a dúvida vai à equipe da RXSync". A data e a versão no topo e o `lastmod` mudam juntos.
- A **v29** (o passo 16) tira a linha "Conversa no chat do site", o prazo "Conversas do chat do site", o cookie do
  Chatwoot e "o do chat do site" da linha do sslip.io; os Termos tiram o endereço do chat da lista (seção 11.2 do plano).

### 6.5 Na CSP (`scripts/montar/csp.mjs` do `rxsync`)

- nada novo de fora: a janela chama só o n8n da RXSync, que todas essas páginas já têm no `connect-src`; o estilo vem
  de arquivo (sem `style-src` livre);
- as páginas que hoje não carregam o chat (o contratar, o onboarding, o conectar) ganham o `assets/chat-maria.js` no
  `script-src 'self'`, que já têm;
- **no passo 16**, sai o `CHAT_DENTRO` (o domínio do Chatwoot e os estilos livres) da página inicial; a `teste.html`
  continua com ele, porque é o chat da clínica.

### 6.6 No lado da Maria (`marialuisa-sistema`)

- o trabalho do `chat.iniciado`: responder no WhatsApp com a dúvida já respondida, tratado como pedido da pessoa (a
  trava 2 e a `ml.e_resposta`), a qualquer hora, e o aviso ao Jean "contato novo pelo chat, com a dúvida";
- o "desculpa a demora" quando o evento chega mais de 10 minutos depois do `ocorrido_em`;
- nenhum campo novo na API.

### 6.7 No mapa (`rxsync-sistema`)

`docs/mapa/site.md` (a janela, as páginas e a CSP), `docs/mapa/sistema.md` (o 45 e o 44), `docs/mapa/banco.md` (a
tabela), `docs/mapa/central.md` (o aviso), `docs/mapa/funcionalidades.md` e o dicionário do `painel-novo.md` (os nomes da
seção 3.2), no mesmo par de PRs.

## 7. Questões respondidas

O Jean aprovou todas as sugestões em 05/12/2026 ([DEC-266](../decisoes.md#dec-266)):

- Q-CM-1 → DEC-266: "Maria" no título da janela; "a Maria Luísa" na Política.
- Q-CM-2 → DEC-266: a conversa só no WhatsApp; medir nas 2 semanas quantos abrem a janela e não deixam o WhatsApp.
- Q-CM-3 → DEC-266: a janela promete "em poucos minutos".
- Q-CM-4 → DEC-266: a dúvida guardada só até a Maria receber (30 dias na reserva) e a prova da caixa por 6 meses, na
  Política nova do passo 15 (ou na v28, se o passo 11 não tiver entrado).
- Q-CM-5 → DEC-266: até 3 pedidos por WhatsApp por hora, sem guardar o IP, mais o campo-isca; sem captcha de terceiro.
- Q-CM-6 → DEC-266: até o passo 17, o "Fale com o suporte" da `teste.html` abre a janela, e a Maria passa ao Jean
  quando a pessoa é cliente.
- Q-CM-7 → DEC-266: na reserva, a dúvida vai à Central (Avisos, Vendas) e um e-mail sem dado pessoal avisa o Jean.
- Q-CM-8 → DEC-266: a Política e os Termos continuam sem o botão.

## 8. As mudanças de 06/12/2026 (DEC-291)

O Jean ligou o touch point `rxsync.chat` do lado da Maria em 06/12/2026, às 20h14, e a janela continuou na reserva ("A
Maria não está respondendo agora."): o lado da RXSync nunca tinha sido ligado (o `chat.iniciado` fora da
`maria_eventos`, então a `rx_chat_estado()` respondia `{maria: false}`). No mesmo dia, ele decidiu as mudanças abaixo.

**O fluxo, antes e depois:**

```mermaid
flowchart TD
  subgraph Antes
    A1[botão] --> A2{estado em 3 s}
    A2 -- sim --> A3[Maria, selo IA, Oi eu sou a Maria] --> A4[dúvida] --> A5[nome, WhatsApp e a caixa obrigatória] --> A6[Receber a resposta no WhatsApp]
    A2 -- não --> A7[A Maria não está respondendo agora] --> A8[dúvida, nome, WhatsApp e a caixa] --> A9[Enviar para a equipe]
    A7 --> A10[Prefere agora? Abrir o chat da equipe]
  end
  subgraph Depois
    B1[botão]
    B2{estado em 5 s}
    B2 -- sim --> B3[RXSync, Atendimento automatizado] --> B4[dúvida] --> B5[nome e WhatsApp; Vamos continuar pelo WhatsApp.] --> B6[Receber a resposta no WhatsApp]
    B1 --> B0[Abrindo o chat, sem campo para escrever] --> B2
    B2 -- não --> B7[Para falar com a RXSync agora, use o formulário de contato] --> B8[Abrir o formulário de contato: o formulário de demonstração da página inicial, o 41; numa aba nova fora da página inicial]
    B7 -. abrir de novo pergunta de novo .-> B0
  end
```

**A árvore** (o site, sem tela nova): o botão do canto, em todas as páginas de venda e de cadastro, abre a janela do
chat; dentro dela, no ar: a dúvida (ou uma sugestão), depois o contato, depois "Enviado"; fora do ar: um passo só, que
leva ao formulário de demonstração da página inicial (a seção de contato do fim da página). Nenhum nível novo.

**Os toques até enviar:** antes, o botão, a dúvida (ou a sugestão), "Continuar", a caixa e "Receber a resposta no
WhatsApp" (mais digitar o nome e o WhatsApp); depois, o mesmo sem a caixa. Fora do ar, 2 toques até o formulário (antes,
a dúvida ia à equipe pela janela).

| O quê | Antes | Depois |
| --- | --- | --- |
| O lado da RXSync | o `chat.iniciado` fora da `maria_eventos` | dentro, pelo `sql/144`, o último PR (depois de a Maria ler a base legal); até lá, o formulário de contato |
| A pergunta do estado | uma vez por página; o que se digitava enquanto esperava sumia no "não" | sem o "sim", de novo a cada abertura; nada para escrever enquanto espera |
| Quanto o site espera o estado | 3 segundos | 5 segundos |
| O título | "Maria" · selo "IA" · "Assistente virtual da RXSync · responde no WhatsApp" · o avatar "M" | "RXSync" · "Atendimento automatizado" |
| A primeira mensagem | "Oi, eu sou a Maria, a assistente virtual da RXSync…" e "Escreva sua dúvida aqui…" | só "Escreva sua dúvida aqui. A resposta chega no seu WhatsApp, em poucos minutos." |
| O botão do canto e a dica | "Tirar uma dúvida com a Maria, assistente virtual da RXSync"; "Dúvidas? Pergunte à Maria" | "Tirar uma dúvida com a RXSync"; "Dúvidas? Fale com a gente" |
| A caixa | "Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pela assistente virtual dela.", obrigatória | sem caixa; "Vamos continuar pelo WhatsApp." (a base legal é o pedido do titular, art. 7º, V) |
| O chat da equipe | "Prefere agora? Abrir o chat da equipe" na reserva e no pedido de uma pessoa | sem atalho (só o `?suporte=1`, até a DEC-288) |
| Fora do ar | a reserva: a dúvida à equipe pela janela | o formulário de contato do site (na página inicial, rola até ele; nas outras, numa aba nova); a dúvida só vai à equipe quando o estado muda entre abrir e enviar |
| A Central (o lead do chat) | "Aceitou o WhatsApp" | "Pediu resposta" (o pedido sem a caixa); "Aceitou o WhatsApp" só para quem marcou uma caixa |
| O que vai à Maria | `consentimento: {whatsapp: true, texto_versao: 2026-12-v1, marcado_em}` | o mesmo, com `base_legal: pedido_do_titular`, o `texto_versao` `pedido-chat-2026-12-v1` e a hora do pedido |
| A Política | v30 | v31: o chat sem a caixa, o contato só para responder ao pedido, o formulário fora do ar, sem o nome no trecho do chat; o "pedido no chat do site" e o "chat da equipe" (o link de suporte) com nomes e prazos distintos |

As fotos da seção 5 são da prancheta de 05/12/2026, de antes desta mudança (a C4, da caixa, e a C8, da reserva, não
valem mais); as da janela de depois estão na descrição do PR da DEC-291.

As fotos novas mostraram um erro que já existia: os botões principais da janela saíam com letra escura no verde (a base
"cor herdada" dos botões vencia a cor do texto do botão). Saiu no mesmo PR do site, com um teste que confere a cor.

**No lado da Maria** (`marialuisa-sistema`, pelo orquestrador): ler o `consentimento.base_legal` do `chat.iniciado` e
guardar a base "pedido do titular" (origem "chat"), não consentimento, e usar esse contato só para responder ao pedido.

**A ordem do Merge:** 1) `rxsync-sistema`, o `sql/143` (sem a caixa, a base legal, a Política v31 aceita; o chat segue
desligado); 2) o site; 3) a Maria (ler a base legal); 4) `rxsync-sistema`, o `sql/144` (liga o chat).

## 9. O chat só cai com a fila parada de verdade (DEC-293, 07/12/2026)

Até aqui, **um** `chat.iniciado` sem entrega há mais de 10 minutos derrubava o chat para todo mundo, e o 44 tenta de novo
um erro da Maria (5xx ou sem resposta) por até 7 dias: um pedido preso podia deixar a janela no formulário de contato por
dias, e a queda não avisava ninguém. O Jean aprovou em 07/12/2026:

- **a regra nova** (`rx_chat_estado`, `sql/145`): o `chat.iniciado` na `maria_eventos`, a URL e a chave da Maria seguem
  iguais; a fila só derruba o chat se, entre os `chat.iniciado` pendentes **criados nas últimas 2 horas**, houver **2 ou
  mais com mais de 10 minutos, ou 1 com mais de 30 minutos**. Os pendentes com mais de 2 horas não contam (o 44 segue
  tentando entregá-los, e cada um já foi à Central aos 10 minutos);
- **o alarme**: quando o chat está fora **por causa da fila** (não porque foi desligado de propósito), o 44 avisa uma vez
  por hora no alarme do sistema (Alertas na Central e o e-mail de emergência, DEC-520), sem dado pessoal, só com quantos
  pedidos esperam e há quanto tempo, e que a janela mostra o formulário de contato;
- **a hora conta do último aviso**: se o chat volta e cai de novo dentro da mesma hora, a segunda queda não avisa; o aviso
  seguinte sai quando completar 1 hora do anterior, se a fila ainda estiver parada;
- **a janela não muda**: o site recebe só `{maria: true}` ou `{maria: false}`; o motivo (`no_ar`, `desligado`,
  `sem_maria` ou `fila_parada`) fica no servidor.

| Fila de `chat.iniciado` pendentes | Antes | Depois |
| --- | --- | --- |
| 1 com 15 minutos | fora | no ar |
| 2 com mais de 10 minutos | fora | fora, com o alarme |
| 1 com 31 minutos | fora | fora, com o alarme |
| 1 com 3 horas | fora | no ar (fora da janela de 2 horas) |
| o `chat.iniciado` fora da lista, a URL ou a chave faltando | fora | fora, sem alarme (desligado de propósito) |

## Fontes

| Fonte | Endereço | Data |
| --- | --- | --- |
| NN/g, "10 Guidelines for Designing Your Site's AI Chatbots" (Kenderova, Rosala e Kohler) | https://www.nngroup.com/articles/ai-chatbots-design-guidelines/ | 24/04/2026 |
| Intercom, "Let your customers know they're speaking with an AI Agent" | https://www.intercom.com/changes/en/96733-let-your-customers-know-they-re-speaking-with-an-ai-agent | 07/2025 |
| Intercom, "Updates to the Messenger" | https://www.intercom.com/help/en/articles/9319961-updates-to-the-messenger | 10/2025 |
| Indie Hackers, "Six ways an AI chatbot can embarrass your SaaS" | https://www.indiehackers.com/post/six-ways-an-ai-chatbot-can-embarrass-your-saas-and-how-to-head-them-off-HdTTH7JMqlpDW45sa8GB | [sem data], visto em 05/12/2026 |
| Wonderchat, "Compare B2B AI chatbot tools" (fornecedor) | https://wonderchat.io/blog/compare-b2b-ai-chatbot-tools | [sem data], visto em 05/12/2026 |
| DocsBot, "Conversational marketing" (fornecedor) | https://docsbot.ai/article/conversational-marketing-2 | [sem data], visto em 05/12/2026 |
| MDN, "ARIA: log role" | https://developer.mozilla.org/en-US/docs/Web/Accessibility/ARIA/Reference/Roles/log_role | vista em 05/12/2026 |
| W3C, técnica ARIA23 (role=log) | https://www.w3.org/WAI/WCAG22/Techniques/aria/ARIA23 | vista em 05/12/2026 |
| W3C, WAI-ARIA APG, "Dialog (Modal) Pattern" | https://www.w3.org/WAI/ARIA/apg/patterns/dialog-modal/ | vista em 05/12/2026 |
| GOV.UK, "Patterns for accessible webchats" | https://accessibility.blog.gov.uk/2016/12/09/patterns-for-accessible-webchats/ | 09/12/2016 |
| Salesforce, "Add Mobile Accessibility for Chat" (fornecedor) | https://developer.salesforce.com/docs/atlas.en-us.snapins_web_dev.meta/snapins_web_dev/embedded_web_mobile_access.htm | vista em 05/12/2026 |
| WebKit Bugzilla, bug 230225 (o teclado no iOS) | https://bugs.webkit.org/show_bug.cgi?id=230225 | visto em 05/12/2026 |
| Chromium blink-dev, "Intent to Ship: Android OSK resizes visual viewport by default" | https://groups.google.com/a/chromium.org/g/blink-dev/c/ge7xTu-VhJ0 | 2022 |
| Comissão Europeia, "Safer and more transparent AI" | https://commission.europa.eu/news-and-media/news/safer-and-more-transparent-ai-2026-08-02_en | 02/08/2026 |
| DLA Piper, "The EU's new guidelines on AI transparency" | https://www.dlapiper.com/insights/publications/2026/08/the-eus-new-guidelines-on-ai-transparency | 10/08/2026 |
| CMS, "EU AI Act transparency: real-world examples" | https://cms.law/en/gbr/legal-updates/eu-ai-act-transparency-real-world-examples | [sem data], visto em 05/12/2026 |
| Senado Federal, PL 2338/2023 | https://www25.senado.leg.br/web/atividade/materias/-/materia/157233 | vista em 05/12/2026 |
| Congresso em Foco, "Relatório sobre regulação da IA deve ser votado na Câmara em maio" | https://www.congressoemfoco.com.br/noticia/118309/relatorio-sobre-regulacao-da-ia-deve-ser-votado-na-camara-em-maio | 05/2026 |
| Diário do Nordeste, "Projetos sobre IA ganham força no Congresso" | https://diariodonordeste.verdesmares.com.br/pontopoder/projetos-sobre-ia-ganham-forca-no-congresso-saiba-o-que-especialistas-alertam-sobre-regulamentacao-1.3770587 | 08/2026 |
| Meta, "Get opt-in for WhatsApp" | https://developers.facebook.com/docs/whatsapp/overview/getting-opt-in | vista em 05/12/2026 |
| CM.com, "WhatsApp updates opt-in and quality rating policy" | https://www.cm.com/blog/whatsapp-updates-opt-in-and-quality-rating-policy/ | [sem data], visto em 05/12/2026 |
| LGPD (Lei 13.709/2018), arts. 5º, 7º, 8º e 9º | https://www.planalto.gov.br/ccivil_03/_ato2015-2018/2018/lei/l13709.htm | 14/08/2018 (texto compilado) |
| A pesquisa da Maria no `saas-standards` (`orquestrador/fila/maria-funcionaria-pesquisa.md`), com a ANPD e a Agendor/Opinion Box | no repositório | 04/12/2026 |
| A pesquisa de design do RXSync ([pesquisa-design.md](pesquisa-design.md)), com a Res. CFM 2.454/2026 e a WCAG 2.2 | no repositório | 2026 |
