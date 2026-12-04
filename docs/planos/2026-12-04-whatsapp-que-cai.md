# O WhatsApp da Dra. Regina que cai: diagnóstico, fluxo e plano (04/12/2026)

<!-- caminhos-antigos: começo (plano datado: os nomes de tela do painel, da Central, do Dokploy e do WhatsApp são os de 04/12/2026, DEC-208) -->

**O que é:** o diagnóstico de por que o WhatsApp da Dra. Regina (CLI-904, a única clínica de verdade) cai, de por que o
"Reconectar" não volta sem o código e de se os avisos chegam. Traz também o fluxo novo do reconectar e o plano do
conserto. Para o Jean, para o orquestrador e para a sessão que for construir.

**Estado:** diagnóstico **pelo código e pela pesquisa**, sem os dados ao vivo; o conserto **não foi construído**. Este PR não
muda nenhum workflow, SQL, tela nem a Evolution:

- o workflow 23 é mexido pelo #319 (a Fase 4), e mudar o comportamento pede o fluxo aprovado antes (seção 7);
- o que mexe na Evolution (as variáveis, a versão, o volume) é do Jean, no Dokploy, com o passo a passo, e só depois de
  conferida a causa (seção 3).

Os dados ao vivo (os registros da Evolution, os alertas, os e-mails, o estado no banco) não puderam ser lidos daqui: os
conectores do n8n RXSync e do Resend não estavam ligados nesta sessão. A seção 2 diz quem lê cada um e onde.

## 1. O que a clínica vê

- A assistente sai do WhatsApp "toda hora". Enquanto está fora, os pacientes caem no WhatsApp da própria clínica, sem
  resposta automática.
- O botão de reconectar "não funciona": ela sempre precisa ler o código de novo no celular.
- Ela achou que desligar o computador derrubava a conexão. **Não derruba:** a conexão fica entre o servidor da RXSync (a
  Evolution) e o celular dela; o computador só mostra o painel.
- **A linha do tempo que já está no repositório:**
  - em 28/11/2026, uma hora depois do go-live, a conexão ficou em `connecting` e não voltou por 3 dias (DEC-223);
  - em 02/12/2026, às 10h30, ela já estava fora (DEC-243), antes da trilha 1 e da troca de versão;
  - na noite de 02/12/2026, o Jean testou o próprio número na mesma instância e desconectou; às 23h, foi gerado um
    código por número para ela (BACKLOG). Os registros desse teste não são uma queda dela;
  - pelo BACKLOG, ela está desconectada desde 02/12/2026, com a Evolution na v2.3.8 (DEC-243).

## 2. O que dá para afirmar só pelo código

### 2.1 O botão

| O que existe hoje | Onde |
|---|---|
| A faixa vermelha "WhatsApp desconectado: a assistente não está respondendo." tem um botão "Reconectar" que **só abre a tela** do WhatsApp da clínica; a clínica precisa tocar de novo, em "Reconectar ou trocar o número" | `rxsync`, `painel/fonte/03_casca.js` |
| "Reconectar ou trocar o número" faz **um caminho só**: pede o código ao 23 (`qr`), que chama o `/instance/connect` da Evolution, e pergunta a cada 4 segundos (`status`). O `status` passa pelo mesmo caminho: se o estado não for `open`, chama o `/instance/connect` de novo. Sem código em uns 45 segundos, manda `qr_nao_veio` e diz à clínica que a RXSync foi avisada | `rxsync`, `painel/fonte/11_conta.js`; o 23, "Pegar QR" (DEC-243) |
| O 23 **nunca** tenta o reinício da instância (`/instance/restart`) nem a saída (`/instance/logout`): a DEC-243 descartou fazer isso sozinho | o 23; DEC-243, "Descartado" |

O que isso quer dizer, por estado da instância na Evolution:

| Estado | O que aconteceu | O código é o caminho certo? |
|---|---|---|
| `close` | o WhatsApp **desfez** o aparelho conectado (sessão encerrada do lado dele) | **sim, e o único.** Nenhum botão volta sem ler o código de novo. É o esperado, mas a tela não diz isso: o nome "Reconectar" promete voltar sem o código |
| `connecting` | a Evolution ainda tem a sessão e está tentando voltar | **não.** Um reinício da instância costuma voltar sem código. O `/instance/connect` nesse estado pode ficar no `{"count": 0}` para sempre (a issue #2437 da Evolution), e a clínica vê "o código não veio". **Esse é um erro nosso de desenho** |
| sem instância | a instância foi apagada | sim: o 23 cria e mostra o código |

### 2.2 A vigia e a linha do tempo

- A vigia do 23 (a cada 10 minutos) só pergunta o estado (`/instance/connectionState`). Uma queda conta depois de **2
  checagens seguidas** fora (20 minutos). Quedas mais curtas não aparecem nos Alertas nem no painel (só nos registros da Evolution).
- Ela **não vê** o caso "open sem receber mensagens" (o defeito que a v2.3.8 corrigiu, DEC-243).
- **O 23 não guarda execução nenhuma**, nem as que dão certo nem as com erro (`saveDataSuccessExecution` e
  `saveDataErrorExecution`: `none`). Por isso a linha do tempo
  das quedas **não está no n8n**. Ela está em dois lugares:
  - nos **Alertas da Central**: um par "📵 WhatsApp DESCONECTADO" e "✅ WhatsApp reconectado" por queda de 20 minutos ou mais, com
    o "Fora do ar desde" e o estado (`close`, `connecting`, ou `erro` e `desconhecido` quando a Evolution não respondeu).
    Ficam 90 dias;
  - nos **registros da Evolution**, no Dokploy, com a hora e o código de cada desconexão. Um "Deploy" pode zerar esses
    registros.
- O estado atual dela fica na `estado_workflows` (workflow `23_conexao`, chave `CLI-904`): `falhas`, `avisado`,
  `desde`, `clinica`.

### 2.3 Os avisos

| Para quem | O que sai | Quando |
|---|---|---|
| A clínica, no painel | a faixa vermelha (o 24 lê a marca `clinica` da vigia) | enquanto a queda durar, se a vigia marcou |
| A clínica, por e-mail | "WhatsApp desconectado — (clínica)", do `contato@rxsync.com.br`, pelo Resend (DEC-223) | **uma vez por queda**. Só sai se, na checagem que confirma a queda (a 2ª seguida ou depois), o estado for `close` ou `connecting`. Não sai numa queda geral (a Evolution sem resposta, ou metade ou mais das clínicas, com pelo menos 3, fora juntas). Só vai se o `email` do cadastro estiver preenchido |
| O Jean | o alerta em Alertas da Central e a notificação no aparelho (o 02); e um e-mail "Alerta na Central", **sem o texto** do alerta, ao e-mail de entrada da Central | em toda queda de 20 minutos ou mais, e na volta |

Dois pontos que podem explicar "ela não recebe aviso":

- **Ela só é vigiada se passar no filtro:**
  - `ativo` SIM;
  - go-live preenchido;
  - instância preenchida;
  - `status` "Ativo" ou "Em teste";
  - a caixa atual igual à caixa do WhatsApp. Com o teste do site aberto (a caixa de teste no lugar), a vigia **não olha** a clínica.
- **Fora desde 02/12/2026 sem voltar** dá **um e-mail só**, por desenho. Se ela leu o código e caiu de novo várias vezes,
  cada queda de 20 minutos ou mais dá um e-mail novo.

## 3. Por que cai: as hipóteses e como conferir cada uma

As hipóteses vão da mais provável para a menos provável. O relato ("sempre precisa ler o código de novo") **não basta**
para separar `close` de `connecting`: hoje o painel só oferece o código, qualquer que seja o estado (seção 2.1). A queda
de 28/11/2026 foi `connecting` e durou 3 dias (DEC-223). Quem separa os casos é o estado escrito em cada alerta (passo 1
abaixo).

| # | Hipótese | O que confirma | O que descarta |
|---|---|---|---|
| H0 | **A sessão existe (`connecting`), mas o nosso fluxo só oferece o código.** Não é a causa da queda, é a causa de ela não voltar sem ler | o estado `connecting` nos Alertas | o estado `close` nos Alertas |
| H1 | **O WhatsApp desfaz o aparelho conectado.** As causas: o celular dela fica muitos dias sem internet; o limite de aparelhos conectados (4 além do celular); o WhatsApp reinstalado ou o número trocado de celular; ou a mesma sessão aberta em dois lugares ao mesmo tempo (dois contêineres da Evolution juntos durante um "Deploy") | nos registros da Evolution, `loggedOut`, `401`, `device_removed`, `conflict` ou `replaced`; o estado `close` nos Alertas; no celular dela, o aparelho da RXSync some de "Aparelhos conectados" | o aparelho continua na lista do celular enquanto a Evolution diz `close` |
| H2 | **A sessão não sobrevive a um reinício da Evolution:** guardada só no Redis sem disco, ou numa pasta sem volume, e não no banco `evolution` | a queda cai na hora de um "Deploy" ou de um reinício do contêiner (o Dokploy mostra); nas variáveis da Evolution, `DATABASE_SAVE_DATA_INSTANCE` desligada, ou o cache no Redis ligado sem volume no Redis | depois de um reinício, a instância volta `open` sozinha |
| H3 | **Um defeito da versão** (a Evolution v2.3.8 e a Baileys dela) | quedas em ondas (a cada uns 50 minutos, ou em horários parecidos); nos registros, `515`, `408`, `Connection Failure` ou `405`; a versão mostrada pela Evolution não é a 2.3.8 | a versão é a 2.3.8 e as quedas não têm ritmo |
| H4 | **A versão do WhatsApp Web que a Evolution anuncia está velha.** Relatado por usuários da Evolution e **não conferido** pela RXSync. Na v2.3.8, a versão é buscada sozinha (a variável antiga `CONFIG_SESSION_PHONE_VERSION` não é mais lida) | os registros mostram a recusa logo depois da leitura do código, ou a mensagem de versão rejeitada | a conexão dura dias depois de ler o código |

**Descartado pelo relato:** desligar o computador (seção 1).

**Quem confere, onde e o quê.** Só leitura: ninguém muda nada.

1. **O Jean, na Central, em Avisos (os Alertas):** as datas e as horas de cada "📵 WhatsApp DESCONECTADO" e "✅ WhatsApp
   reconectado" da Dra. Regina desde 01/12/2026, com o estado escrito no alerta (`close` ou `connecting`). Manda a
   lista ao orquestrador. É a linha do tempo.
2. **O Jean, no Dokploy, na Evolution:**
   - nos **Logs**, procura as palavras `loggedOut`, `401`, `device_removed`, `conflict`, `replaced`, `515`, `408` e
     `Connection Failure`. Manda **só a hora e a palavra**, nunca a linha inteira: a linha pode ter o número de telefone;
   - em **Environment**, manda só os **nomes** destas variáveis e se cada uma está `true` ou `false`, sem nenhum
     endereço, senha ou chave:
     - `DATABASE_SAVE_DATA_INSTANCE` e `DATABASE_SAVE_DATA_NEW_MESSAGE`, e se a `DATABASE_CONNECTION_URI` existe (só
       se existe, nunca o valor);
     - `CACHE_REDIS_ENABLED`, `CACHE_REDIS_SAVE_INSTANCES` e `CACHE_LOCAL_ENABLED`;
     - `DEL_INSTANCE`;
     - se existe a `CONFIG_SESSION_PHONE_VERSION` (se existir, é sobra antiga: a v2.3.8 não a lê);
   - em **Volumes** (ou no Compose), se existe um volume para a pasta das instâncias da Evolution e para o Redis;
   - em **General** (ou no Compose), a imagem: tem de ser `evoapicloud/evolution-api:v2.3.8`;
   - em **Deployments** (ou **Monitoring**), as datas e as horas dos "Deploy" e dos reinícios desde 01/12/2026.
3. **O orquestrador, pelo conector do Resend** (só leitura): os e-mails com o assunto "WhatsApp desconectado — "
   desde 01/12/2026, com a hora e o estado da entrega (entregue, aberto, devolvido); e se os e-mails "Alerta na
   Central" chegaram ao Jean.
4. **O orquestrador, pelo conector do n8n RXSync** (só leitura): o detalhe do 23 (que está ligado, e a vigia de 10 minutos). Do 02 (Avisos) só existem as
   execuções com erro (ele não guarda as que dão certo); as do 23 não existem (seção 2.2).
5. **O Jean, na Central, na ficha da Dra. Regina:** o `status`, se o teste do site está aberto e se o e-mail do
   cadastro está preenchido (o filtro da seção 2.3).
6. **A Dra. Regina, no celular (o Jean pede):**
   - no WhatsApp, em Aparelhos conectados, quantos aparelhos aparecem e se há algum que ela não usa mais;
   - se o WhatsApp foi reinstalado ou mudou de celular desde 01/12/2026;
   - se o celular fica sem internet por muito tempo, ou com a economia de bateria forte.

**Como ler o resultado:**

- `close` com `401` ou `loggedOut` fora da hora de um "Deploy": H1. O conserto é o do celular (seção 6, passo 1) mais o
  fluxo novo (seção 5).
- `close` na hora de um "Deploy" ou de um reinício: H2. O conserto mexe na Evolution: é o plano da seção 7, PR C.
- `connecting` que não volta sozinho: H0. O conserto é o fluxo novo (seção 5, o reinício antes do código).
- `connecting` em ondas: H3 ou H4. É a Evolution: plano da seção 7, PR C.

## 4. A trilha 3 de amanhã (#321) muda algo?

**Muda, e serve de teste.** Na trilha 3 (05/12/2026), a Evolution para e volta com o banco `evolution` copiado no
Postgres dedicado novo. O plano da Fase 4 conta com "a Evolution reconecta as instâncias sozinha pela sessão guardada"
(seção 6.2, passo 3) e, na trilha 3 (seção 6.4, passo 4), já prevê o código e o aviso de reserva, se a clínica precisar
ler de novo.

- **Se a sessão está no banco** (H2 descartada): a cópia leva a sessão, e a Dra. Regina **não** precisa ler o código.
- **Se a sessão está só no Redis ou numa pasta sem volume** (H2 confirmada): a trilha 3 **derruba** a conexão dela, e
  ela lê o código de novo depois da janela.
- **Por isso:** a conferência das variáveis (seção 3, passo 2) vem **antes** da janela da trilha 3. Com H2 confirmada, o
  Jean combina com a Dra. Regina a leitura do código logo depois da janela.
- **Se a sessão estiver no Redis** (`CACHE_REDIS_SAVE_INSTANCES` = `true`), a trilha 3 **não testa** a H2: o Redis
  não reinicia na janela.
- **Para não abrir a mesma sessão em dois lugares (H1):** na 6.4, o Jean **para** a Evolution antes de trocar o banco e
  só depois a sobe, em vez de fazer um "Deploy" direto, que pode subir o contêiner novo com o antigo ainda ligado. O
  orquestrador confere isso no roteiro do #321. Este PR não muda o #321.
- **Depois da janela:** o estado dela na Evolution (`open` ou não) é o resultado do teste de H2.

Nada disto muda o ensaio 2 nem a janela da trilha 2 de hoje (04/12/2026): elas mexem no n8n, não na Evolution.

## 5. O fluxo novo do reconectar (para aprovar antes do design e do código)

Quem: o dono da conta, no painel; a equipe vê a faixa e o "Avise o dono da conta". O que precisa: voltar a atender no
WhatsApp, com o menor número de toques, e entender quando o celular precisa ler o código.

```mermaid
flowchart TD
  F[A faixa: WhatsApp desconectado] -->|toque em Reconectar| R[O 23 pergunta o estado]
  T[A tela do WhatsApp da clínica] -->|toque em Reconectar ou trocar o número| R
  R -->|open| OK[Já está conectado: a faixa some]
  R -->|connecting| RE[O 23 reinicia a instância e espera até uns 30 s]
  RE -->|voltou open| OK2[Reconectado sem código]
  RE -->|não voltou| LO[O 23 encerra a sessão velha e pede um código novo]
  R -->|close ou sem instância| QR[O código na tela, com o texto: o WhatsApp desfez a conexão]
  LO --> QR
  QR -->|lido no celular| OK3[Conectado]
  QR -->|não veio em uns 45 s| NV[O aviso de hoje: qr_nao_veio, a RXSync avisada]
  RE & LO -->|o 23 grava| AV[Alerta ao Jean: o que o 23 fez e quando]
```

**Os toques:**

| Caso | Hoje | Depois |
|---|---|---|
| A sessão ainda existe (`connecting`) | faixa e botão (**2 toques**); o código não vem; ela espera 45 s e escreve à RXSync | **1 toque** na faixa; volta sozinha, sem ler |
| O WhatsApp desfez (`close`) | faixa e botão: **2 toques** e a leitura | **1 toque** na faixa e a leitura |

**O texto do caso `close`**, no lugar do código: a assistente saiu porque o WhatsApp desfez a conexão do aparelho. Para
voltar, abra o WhatsApp no celular da clínica, toque em Aparelhos conectados, depois em Conectar um aparelho, e leia
este código. As mensagens dos pacientes continuam chegando no WhatsApp da clínica enquanto isso.

**O que fica igual:**

- só o dono pede o código;
- o link de conexão não mostra código depois do go-live;
- o `qr_nao_veio` e o alerta ao Jean ficam como estão.

**O que precisa de decisão:** o reinício e a saída pedidos por um toque do dono substituem o "Descartado" da DEC-243 (a
Q-WA-1, seção 8).

## 6. O que fazer hoje, sem mexer em produção

1. **O Jean pede à Dra. Regina**, antes de ela ler o código de novo:
   - **primeiro**, dizer ao Jean quais aparelhos aparecem no WhatsApp do celular da clínica, em Aparelhos conectados, e
     se o da RXSync está lá (seção 3, passo 6);
   - **só depois**, apagar os que ela não usa, inclusive conexões antigas da RXSync;
   - deixar o WhatsApp atualizado, o celular com internet e o WhatsApp fora da economia de bateria;
   - anotar a hora em que perceber a próxima queda.
2. **A Dra. Regina lê o código pelo painel** (o botão "Reconectar ou trocar o número" na tela do WhatsApp da clínica).
   Isso não mexe no ensaio nem na janela de hoje. Se o código não vier, o Jean recebe o alerta.
3. **O Jean e o orquestrador fazem a conferência da seção 3** (só leitura): o passo 2, antes da trilha 3 de amanhã.
4. **O orquestrador escreve na conversa** a hipótese que ficou de pé e o PR que vem (seção 7).

## 7. O conserto: os PRs e a ordem

Tudo depois da Fase 4 (o #322 no ar), para não mexer no 23 enquanto o #319 está aberto, e depois de o Jean aprovar o
fluxo da seção 5.

| PR | Repositório | O que muda | Depende de |
|---|---|---|---|
| A | `rxsync-sistema` | o 23 ganha a ação `reconectar`: o estado, depois o reinício (`connecting`), depois a saída e o código novo, ou o código direto (`close`). Mais o alerta do que o 23 fez, o texto do caso `close`, a DEC nova, o mapa (`clientes.md`, `painel-novo.md`, `funcionalidades.md`) e os cenários | o fluxo aprovado (Q-WA-1); o #322 no ar |
| B | `rxsync` (site) | o "Reconectar" da faixa já começa a reconectar, sem passar pela tela; o texto do caso `close`; a lista dos caminhos | o PR A no ar (ordem do Merge: A, depois B) |
| C | `rxsync-sistema` (só o plano) e o Dokploy (o Jean) | só se a seção 3 confirmar H2, H3 ou H4: a variável, o volume ou a versão da Evolution, com o passo a passo e a volta. **É recurso do servidor: para e pergunta ao Jean antes** | a conferência da seção 3 |

## 8. Questões abertas para o Jean

- **Q-WA-1.** Quando o dono toca em "Reconectar", o 23 pode reiniciar a instância e, se ela não voltar, encerrar a sessão
  velha e pedir um código novo? Isso substitui o "Descartado" da DEC-243 só no caso do toque do dono. **Sugestão:** sim.
  É a clínica pedindo, e o 23 nunca faz isso sem um toque.
- **Q-WA-2.** A vigia de 10 minutos pode **reiniciar** sozinha a instância que está em `connecting` há 2 checagens
  (nunca encerrar a sessão)? **Sugestão:** sim, uma vez por queda e com alerta ao Jean. O reinício não apaga a sessão
  e pode trazer a assistente de volta sem a clínica perceber. Isso substitui a parte "sozinho" do "Descartado" da DEC-243.
- **Q-WA-3.** O botão da tela continua "Reconectar ou trocar o número"? **Sugestão:** sim. O caminho já é citado nos
  e-mails e nos avisos (DEC-208); o texto do caso `close` explica o código.
- **Q-WA-4.** Quando o painel está aberto no próprio celular da clínica, não dá para ler o código na mesma tela. O fluxo
  oferece também o código por número (a Evolution já gerou um em 02/12/2026)? **Sugestão:** sim.

## 9. Fontes (pesquisa de 04/12/2026)

- A issue #2437 da Evolution (o `{"count": 0}` e os erros `515` e `408`):
  <https://github.com/evolution-foundation/evolution-api/issues/2437>.
- As variáveis da Evolution v2: <https://doc.evolution-api.com/v2/en/env> e o `env.config.ts` da v2.3.7
  (<https://raw.githubusercontent.com/EvolutionAPI/evolution-api/2.3.7/src/config/env.config.ts>).
- A conexão, o reinício e a saída da instância (um espelho de terceiros da documentação da Evolution):
  <https://www.mintlify.com/EvolutionAPI/evolution-api/whatsapp/connections>.
- A sessão que se perde quando a Evolution reinicia (o cache sem disco):
  <https://dev.to/nuvits/evolution-api-disconnecting-or-no-qr-code-in-docker-ed7>.
- Os relatos de quedas e de pedido de código novo:
  - <https://github.com/EvolutionAPI/evolution-api/issues/2026>;
  - <https://github.com/evolution-foundation/evolution-api/issues/1511>;
  - <https://github.com/evolution-foundation/evolution-api/issues/1541>.
