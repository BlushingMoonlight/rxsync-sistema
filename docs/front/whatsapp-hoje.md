# O WhatsApp da clínica em Hoje e o teste em paralelo (DEC-352)

<!-- caminhos-antigos: começo (documento de trabalho: cita os caminhos do painel de 11/12/2026 e os da proposta, que só existem depois do código; DEC-208) -->

**O que é:** o desenho, nos 3 passos do [método](metodo.md), de duas decisões do Jean de 11/12/2026: o estado do
WhatsApp da clínica e o "Reconectar" na primeira tela (Hoje), e o "Testar a assistente" que nunca tira a assistente do
WhatsApp. Este documento é para o Jean (que aprova pelas fotos) e para a sessão que vai escrever o código.

**Estado:** o fluxo, o encaixe e a prancheta saíram, e o Jean aprovou a prancheta e as 5 respostas da seção 7 como
estavam sugeridas (11/12/2026, 19h05; DEC-352). O código saiu em 11/12/2026 (o 23, o 10, o 24, o `sql/195`, o `sql/196` e o painel; a seção 5 diz como ficou).
O conserto urgente do mesmo dia (a vigia olhando também a clínica com o teste aberto, DEC-351) é anterior e não depende
deste desenho.

**A prancheta:** `_pranchetas/whatsapp-hoje.html` no `rxsync` (a pasta começa com "_": o GitHub Pages não a publica).
As fotos (390, 820 e 1024 px), feitas pelo `scripts/prancheta_fotos.mjs` de lá, ficam no ramo à parte
[`capturas-whatsapp-hoje`](https://github.com/BlushingMoonlight/rxsync-sistema/tree/capturas-whatsapp-hoje/docs/front/fotos/whatsapp-hoje).
Os nomes, o número e o código são inventados.

## 1. O problema real (11/12/2026)

Uma clínica cliente ficou sem atendimento:

1. alguém tocou em "Testar a assistente". O teste **troca a caixa** da clínica: o workflow 23 (`testar`) grava no
   `cadastro.inbox_id` a caixa do teste no lugar da do WhatsApp, e a assistente para de responder no WhatsApp até alguém
   tocar em "Voltar a atender no WhatsApp";
2. o teste ficou aberto, esquecido, e o WhatsApp caiu nesse meio-tempo (a vigia não olhava essa clínica: o conserto é a
   DEC-351);
3. a dona não achou onde reconectar: o botão fica em Conta › Assinatura e WhatsApp › WhatsApp da clínica, e a Conta abre
   no primeiro assunto, Plano e pagamento. Ela foi parar lá.

Contando os toques do celular, do Hoje até a assistente de volta, eram **5 toques em 3 telas**, sem nada que levasse até
lá: Conta (1) › WhatsApp da clínica (2) › "Reconectar ou trocar o número" (3) › ler o código › Assistente (4) › "Voltar a
atender no WhatsApp" (5). Dois estados escondiam um ao outro: a faixa mostra um estado por vez, e "Atendendo só no
teste" vinha antes do "WhatsApp desconectado".

## 2. A pesquisa: o teste nunca tira a assistente do ar

O mercado separa o teste do atendimento de verdade. Nenhum dos produtos olhados tira o robô do canal para testar:

| Produto | Como testa | O que acontece com quem está sendo atendido |
| --- | --- | --- |
| Intercom Fin | "Preview" na área de treino, com a mesma configuração; as mudanças podem ir num "release" antes de publicar ([Use Fin previews](https://www.intercom.com/help/en/articles/12599471-use-fin-previews); [Releases](https://www.intercom.com/help/en/articles/16041751-releases-for-fin-beta)) | Nada muda: o teste é "without impacting customers", e as conversas do teste ficam fora dos relatórios. O Fin publicado só muda quando o release é publicado. |
| Zendesk (AI agents) | "Test AI agent" abre um widget de teste com as configurações ativas ([Testing conversation flows](https://support.zendesk.com/hc/en-us/articles/8357758879130-Testing-conversation-flows-in-AI-agents)) | O canal segue; os chats de teste ficam no registro e não contam como resolução. |
| ManyChat | "AI Playground" ("Test AI"): simula conversas antes de ir ao ar ([anúncio](https://community.manychat.com/product-updates/ai-playground-test-your-ai-detect-knowledge-gaps-and-go-live-with-confidence-9189); [Preview](https://help.manychat.com/hc/en-us/articles/14281198254620-Preview-in-Manychat)) | É uma área à parte; o texto não fala em pausar o canal. |
| WATI (WhatsApp) | Um número de teste conversa com o número da empresa ([como testar](https://support.wati.io/pt-BR/articles/11463032-como-testar-seu-chatbot-no-wati)) | O robô continua no número da empresa: o teste é mais um contato. |
| Blip (Take) | Ambiente de teste para contatos ([Test Environment](https://help.blip.ai/hc/en-us/articles/42949134091031-Test-Environment-for-Contacts-with-Shared-Username)) | Separado do atendimento. |

**Conclusão:** a direção proposta pelo orquestrador se confirma. O teste roda **em paralelo**, no link do teste, com a
mesma configuração, enquanto os pacientes seguem atendidos. Não existe estado "só no teste" nem botão "Voltar".

**O único motivo para o contrário** seria testar uma mudança **antes** de ela valer para os pacientes (o "release" do
Intercom). No painel não há rascunho: cada campo salva ao sair (P13, regra 6), então o que se testa já é o que os
pacientes recebem. Tirar a assistente do WhatsApp nunca protegeu ninguém disso; só calou os pacientes. Um rascunho de
verdade seria outra função, com outro fluxo (resposta 5, seção 7: não agora).

**O que o mercado faz e entra aqui:** as conversas do teste ficam fora dos números (Intercom e Zendesk).

## 3. O fluxo das informações (passo 1, sem visual)

### 3.1 Do "o WhatsApp caiu" ao "voltou"

- **Quem:** o dono e a equipe (a equipe costuma estar na recepção, com o celular da clínica na mão).
- **O quê:** saber que o WhatsApp caiu e reconectar com o celular da clínica.
- **Em que ordem:** primeiro o que precisa de ação (caiu → reconectar), depois o resto do dia (regra 2).
- **Onde é o lugar natural:** **Hoje**, a primeira tela, onde a pessoa já está quando abre o painel ou chega pelo e-mail
  "WhatsApp desconectado". Não na Conta: a Conta é do que é raro (plano, pessoas, contrato).
- **Quantos toques:** **1** ("Reconectar") e ler o código no celular da clínica. Antes: 5.
- **Com que frequência:** raro, mas urgente: cada minuto é paciente sem resposta.

Passo a passo:

1. **A vigia confirma a queda** (o workflow 23, de 5 em 5 minutos; 10 minutos fora, ou na hora com o aparelho desfeito
   pelo WhatsApp; DEC-257). A assistente para (DEC-331), o e-mail "WhatsApp desconectado" sai à clínica, o alerta ao
   Jean e o evento da Maria (DEC-279), como hoje.
2. **O estado no alto de todas as telas** diz "Desconectado". Fora de Hoje, uma faixa diz "WhatsApp desconectado: a
   assistente parou." com "Reconectar", que leva ao bloco de Hoje já pedindo o código (1 toque).
3. **Em Hoje, o bloco "WhatsApp da clínica" sobe para o alto**, com o que houve, desde quando, o que isso faz com os
   pacientes e a única ação principal da tela, "Reconectar". Em Hoje não há faixa: o bloco já é o aviso (um aviso por
   vez, regra 3; como a pausa, DEC-317).
4. **"Reconectar" abre o código no próprio bloco**, sem trocar de tela: os 3 passos no WhatsApp do celular e o código.
   No próprio celular da clínica, "Estou no celular da clínica" troca o código pelo de números (DEC-251). "Pedir um
   código novo" e o "código não veio" (DEC-243) ficam como hoje.
5. **Conectou:** o bloco diz "Conectado. A assistente volta a responder sozinha em até 5 minutos." Nenhum toque a mais:
   a vigia religa a assistente na checagem seguinte (DEC-331). O estado no alto passa a "Atendendo".
6. **Conectado, no dia a dia:** o bloco fica em uma linha no lugar do estado do molde A ("Conectado, a assistente está
   respondendo", o número mascarado e a hora da última checagem). Um toque leva a Conta › WhatsApp da clínica (o número
   e "Trocar o número", que é raro).

**A equipe:** vê o mesmo bloco e também reconecta o **mesmo** número (resposta 1); trocar o número continua só do dono.

**Nunca conectou:** o bloco é "Falta conectar o WhatsApp", com "Conectar o WhatsApp" (principal) e "Testar a
assistente" (secundário), como o cartão de hoje (#225, item 22), agora no mesmo lugar dos outros estados.

### 3.2 O teste em paralelo

1. **Quem:** o dono e a equipe, quando mudam o que ela sabe ou querem ver como ela responde. Raro.
2. **Onde:** no topo do Assistente (o lugar de hoje) e, para quem nunca conectou, também no bloco de Hoje.
3. "Testar a assistente" abre a folha: "Converse com ela como se fosse um paciente. É a mesma assistente, com o que
   está salvo agora.", "Os pacientes continuam sendo atendidos no WhatsApp enquanto você testa." e "As conversas do teste
   não entram em Resultados." "Abrir o teste" abre o `teste.html`.
4. **Nada sai do ar**, então não há confirmação (nível 0, antes nível 2) e **não há "Voltar"**: fechar a aba do teste é
   o fim do teste. O link do teste continua valendo para a próxima vez.
5. Com o WhatsApp caído, o teste continua funcionando (resposta 3), e o Assistente mostra a faixa com "Reconectar".
6. A consulta marcada no teste nunca tira a vaga de um paciente (resposta 4).

```mermaid
flowchart TD
  T([Dono ou equipe: Testar a assistente]) --> F[Folha: os pacientes continuam no WhatsApp]
  F -->|Abrir o teste| W[teste.html: conversa no link do teste]
  W --> IA[A mesma assistente, a mesma configuração]
  P([Paciente no WhatsApp]) --> IA
  IA -->|resposta| W
  IA -->|resposta| P
  Q([A vigia: o WhatsApp caiu]) --> H[Hoje: o bloco sobe, Reconectar]
  H -->|1 toque + ler o código| C[Conectado]
  C -->|até 5 minutos, sozinha| IA
```

### 3.3 O link de conexão do e-mail e o número (DEC-355, decisão do Jean de 12/12/2026)

**Uma linha:** quem conecta (pela sessão do painel ou pelo link de conexão do e-mail, antes ou depois do go-live) só
conecta o número da clínica: antes do go-live, o escolhido no painel (DEC-310); depois, o do cadastro. Outro número →
desconecta na hora, nada é gravado e a resposta diz "o número se escolhe no painel" (antes do go-live) ou "trocar o
número é só com o dono" (depois); o go-live nunca grava um número diferente do escolhido. Só o dono, pela sessão do
painel e depois do go-live, troca o número ("Trocar o número"). Nenhum toque a mais e nenhuma tela nova: muda só a
resposta e o e-mail ao dono. Quando só o ciclo de 5 minutos do go-live acha o outro número (a página do link já estava
fechada), o dono recebe o mesmo e-mail, uma vez por ocorrência (DEC-359): o ciclo seguinte, com a conexão ainda aberta ou já
fechada, não repete.

```mermaid
flowchart TD
  L([Link do e-mail ou painel: o código lido]) --> N{O número conectado é o da clínica?}
  N -->|sim| S[Conectado; antes do go-live, o ciclo vai ao ar com o escolhido]
  N -->|não, e é o dono pela sessão depois do go-live| G[Grava o número novo]
  N -->|não, nos outros casos| D[Desconecta na hora, nada é gravado]
  D --> R1[Antes do go-live: o número se escolhe no painel]
  D --> R2[Depois: trocar o número é só com o dono]
  D --> E[E-mail ao dono, menos quando foi ele pela sessão]
```

## 4. O encaixe (passo 2)

### 4.1 A árvore, antes e depois (só as linhas que mudam)

| | Antes | Depois |
| --- | --- | --- |
| Hoje | faixa de estado · primeiros passos · precisa de você · consultas… (o cartão de estado só quando pausada, desconectada ou sem WhatsApp) | **WhatsApp da clínica** (sempre: uma linha quando conectado; o bloco com a ação quando caiu, reconectando ou nunca conectou) · precisa de você · consultas… |
| Assistente | estado (Atendendo · Testar) no topo; "Voltar a atender no WhatsApp" com o teste aberto | estado (Respondendo no WhatsApp · Testar) no topo; **sai o "Voltar a atender no WhatsApp"** |
| Conta › Assinatura e WhatsApp › WhatsApp da clínica | o número, "Reconectar ou trocar o número" | fica (o número e trocar o número, o raro); o reconectar do dia a dia passa a Hoje |
| Faixa no alto | sem conexão › fim ou suspensa › pausada › **atendendo só no teste** › Termos › crie sua senha | sem conexão › fim ou suspensa › pausada › **WhatsApp desconectado** › Termos › crie sua senha (fora de Hoje) |

Nenhum nível novo: Hoje é o primeiro nível (regra 6).

### 4.2 Os moldes

- **Hoje, molde A:** onde estou → **estado (o WhatsApp da clínica)** → o que precisa de mim → o conteúdo → os números.
  Caiu, o bloco é o "precisa de mim" mais urgente e leva a única ação principal da tela. No iPad deitado e no
  computador, a coluna da esquerda (fotos 1024).
- **O código, um pedaço do molde F dentro do bloco:** os passos numerados, o código e o estado em palavra ("Esperando o
  WhatsApp ler o código…"); sem "Continuar", porque quem avança é o WhatsApp.
- **Assistente, molde D:** o estado do que a tela controla no topo.
- **A folha do teste, molde H:** título, o texto, "Fechar" e "Abrir o teste".

### 4.3 O dicionário (seção 2 do [painel-novo.md](../mapa/painel-novo.md))

| Sai | Entra (ou fica) |
| --- | --- |
| **Atendendo só no teste** (o estado e a faixa) | — (não existe mais) |
| **Voltar a atender no WhatsApp** (o botão) | — |
| — | **WhatsApp da clínica** passa a ser também o nome do bloco de Hoje |
| — | **Reconectando** e "Esperando o WhatsApp ler o código…" (o estado em palavra entre o "Reconectar" e o "Conectado") |
| — | **Voltando** (o estado no alto entre o "Conectado" e a assistente de volta, até 5 minutos; foto H5) |
| "Ainda não está no ar" no estado do alto de quem **nunca conectou** | **Falta conectar** no estado do alto, e **Falta conectar o WhatsApp** no bloco de Hoje. "A assistente ainda não está no ar" fica só para o WhatsApp conectado com o go-live parado (DEC-315) |
| — | "Conectado. A assistente volta a responder sozinha em até 5 minutos." (a volta, sem botão) |
| — | **Estou no celular da clínica** (o código de números, DEC-251, no bloco) |
| — | **Abrir o teste** (o botão da folha "Testar a assistente") |

A prancheta (H6) mostra "Ainda não está no ar" no estado do alto: no código, vale o nome desta tabela.

Ficam como estão: "Conectado, a assistente está respondendo", "Desconectado, a assistente parou", "Reconectar",
"Pedir um código novo", "Falta conectar o WhatsApp", "Conectar o WhatsApp", "Testar a assistente".

### 4.4 Toques e confirmação

| Ação | Onde | Toques no celular | Confirmação | Quem |
| --- | --- | --- | --- | --- |
| Ver se o WhatsApp está conectado | Hoje (e o estado no alto) | 0 | — | dono e equipe |
| Reconectar | Hoje, ou a faixa de qualquer tela | 1 | 0 (só mostra o código) | dono e equipe (só o mesmo número; resposta 1) |
| A assistente volta | — | 0 (sozinha) | — | — |
| Testar a assistente | Assistente; Hoje sem WhatsApp | 2 (Testar › Abrir o teste) | 0 (nada sai do ar) | dono e equipe |
| Voltar a atender no WhatsApp | — | sai | — | — |

## 5. O que muda no servidor

Saiu no código de 11/12/2026 (DEC-352), com três ajustes ao que estava escrito: no item 2, a consulta do teste não é
gravada (no teste, criar, cancelar, remarcar, a fila e o Reservio não gravam; os horários livres são os de verdade); no item
6, a equipe reconecta só depois do go-live (`sql/195`); e o "Fechar o teste ao conectar" do item 5 fica, com o `whatsapp`
do 23 e o 24 também fechando o teste aberto, para não haver janela antes do `sql/196`; e a vigia confere o número conectado
antes de religar: com outro número, só não religa a parada e avisa o Jean (a equipe reconecta só o mesmo número; quem
desconecta é o status do painel, quando foi a equipe). Em 15/12/2026, sem nenhuma clínica com o teste aberto, saíram o "Fechar o teste ao
conectar", o `whatsapp` do 23 e o fechar do teste do 24 (DEC-398); as funções saíram no `sql/215`.

1. **O workflow 23, `testar`:** cria ou reaproveita a caixa de teste do Chatwoot como hoje, mas grava **só** o
   `inbox_id_teste` e o `website_token`. **Nunca** grava o `inbox_id` (que fica sempre a caixa do WhatsApp) e **nunca**
   grava o `ativo`: hoje o "Gravar inbox no cadastro" grava `ativo = 'SIM'`, o que desfaz em silêncio a pausa de propósito
   e a parada pela desconexão (DEC-331, DEC-334). A confirmação de nível 2 e o aviso "saiu do WhatsApp" saem da resposta.
2. **O workflow 10, "Ler cadastro":** acha a clínica pela caixa do WhatsApp **ou** pela do teste
   (`inbox_id = $1 OR inbox_id_teste = $1`). A conversa do teste já é reconhecida (`EH_TESTE`); ela não entra nos números
   de Resultados e não manda nada pelo WhatsApp. Com o `ativo` NAO, o teste segue a resposta 3. A consulta do teste segue
   a resposta 4: o PR de código confere primeiro o que o teste faz hoje na agenda.
3. **A troca de caixa acaba:** saem o `whatsapp` do 23 ("Voltar inbox ao WhatsApp", "Pode voltar ao WhatsApp?",
   "Responder (voltou)" e "Responder (não voltou)") e o `conta.atendendo_teste` do 24. Para o painel em cache, o `whatsapp`
   responde `ok` por um tempo ("O teste não tira mais a assistente do WhatsApp."), depois sai.
4. **As clínicas que estão com o teste aberto hoje** (resposta 2): um SQL novo devolve o `inbox_id` para o
   `inbox_id_whatsapp`, no molde da `rx_teste_fechar` (`sql/193`, DEC-351). Não apaga nada. A lista sai de uma consulta só
   de leitura na descrição do PR, sem nomes. Os pontos do revisor:
   - **só age onde deve:** `inbox_id = inbox_id_teste` **e** o `inbox_id_whatsapp` não vazio; sem a caixa do WhatsApp
     guardada (quem nunca conectou), a linha fica como está;
   - **é idempotente:** rodar de novo não acha ninguém (o `inbox_id` já é o do WhatsApp) e não muda nada;
   - **a ordem:** o 23 novo (o `testar` sem a troca de caixa) e o 10 novo (que acha a clínica também pela caixa do teste)
     são publicados **antes** desse SQL. Se o SQL viesse antes, o `testar` antigo poderia trocar a caixa de novo, e o
     10 antigo deixaria o chat do teste sem clínica. Por isso o SQL vai num segundo PR, depois que a Action publicou o
     23 e o 10 (ou na mesma publicação, com a ordem conferida no PR);
   - **o `ativo`:** o SQL **não mexe no `ativo`**. O `testar` antigo gravava `ativo = 'SIM'`, e não há como distinguir
     esse SIM de um SIM legítimo. A descrição do PR traz uma consulta só de leitura das clínicas com o teste aberto e o
     `ativo` SIM com uma marca de pausa de propósito (`pausa_pedido_em`, `pausa_central_em`) ou suspensas: se houver
     alguma, o Jean decide uma a uma, pela Central, antes do Merge.
5. **A vigia (23):** com a DEC-351 ela já olha toda clínica no ar; sem a troca de caixa, não sobra caso "com o teste
   aberto". O "Fechar o teste ao conectar" (`rx_teste_fechar`, DEC-351) deixa de ter o que fechar e sai junto com o
   `whatsapp`, depois do SQL do item 4.
6. **O 24 (`abrir`):** manda o estado do WhatsApp num campo só (`conectado`, `desconectado`, `precisa_ler`,
   `nunca_conectou`), com a hora da última checagem; o "reconectando" é só da tela (entre o "Reconectar" e o `status`).
   A permissão do `qr` para a equipe, só o mesmo número (resposta 1; `rx_painel_acao_nivel`); trocar o número segue só do dono.
7. **Os textos que citam o caminho antigo:** o e-mail "WhatsApp desconectado" do 23, o texto do "Voltar" da DEC-351 e a
   lista dos caminhos (`caminhos_validos.json`, gravada no `rxsync` e copiada para cá) passam a "Hoje, botão
   Reconectar". A assistente de gestão e o assistente da Central leem a lista nova (`node scripts/ia_listas.mjs --gravar`).
8. **O mapa no mesmo par de PRs:** `clientes.md` (23), `atendimento.md` (10), `painel-novo.md` (dicionário, estados,
   ações 92 e 93, a ordem da faixa e a tela Hoje), `painel.md` e `funcionalidades.md` (3.11, 3.52, 3.52a, 3.68).

## 6. A lista de conferência do método

1. Fluxo: seção 3. 2. Árvore: 4.1. 3. Toques: 1 para reconectar (era 5). 4. Molde A em Hoje, D no Assistente, H na
folha. 5. Uma ação principal por tela: em Hoje, "Reconectar" ou "Conectar o WhatsApp"; conectado, nenhuma. 6. Nenhuma
ação rápida nova. 7. Nada semanal em "Mais"; nenhum nível novo. 8. Dicionário: 4.3. 9. Caminhos: no PR de código. 10.
Confirmação: 4.4. 11. Um aviso por vez: em Hoje o bloco, nas outras telas a faixa; nunca os dois. 12. Só tokens (a
prancheta usa o `tokens.css` e o estilo do painel). 13. Fotos a 390, 820 e 1024 px. 16. Sem abas novas; "‹ Voltar" não
muda. 18. Nenhum cartão dentro de cartão. 21. Sem "garante" nem promessa: "em até 5 minutos" é o intervalo da vigia.
22. O estado com cor, ponto e palavra.

## 7. As respostas do Jean (11/12/2026, 19h05; DEC-352)

O Jean aprovou a prancheta e as 5 questões como estavam sugeridas.

1. **A equipe também reconecta:** sim, só o **mesmo** número (é a equipe que costuma estar com o celular da clínica, e o
   código só conecta quem tem o WhatsApp daquele número na mão); trocar o número continua só do dono. A prancheta (H3)
   já mostra assim.
2. **As clínicas com o teste aberto voltam ao WhatsApp sozinhas, no Merge do código:** sim, pelo SQL do item 4 da
   seção 5 ("conectou, volta sozinho"), com a lista conferida na descrição do PR, sem nomes.
3. **O teste com a assistente parada** (muda, da DEC-351, só a parte em que a parada pela desconexão calava o chat do
   teste): com a parada pela desconexão, o teste responde (dá para conferir enquanto
   reconecta, e nada vai ao WhatsApp); com a pausa de propósito, a suspensão ou o fim do contrato, o teste diz que ela
   está pausada, como hoje.
4. **A consulta marcada no teste não tira a vaga de um paciente:** o PR de código confere primeiro o que o teste faz hoje;
   se ele grava a consulta, ela entra marcada como teste e é desfeita sozinha no fim da conversa do teste (ou o teste
   mostra os horários livres e não grava).
5. **Sem rascunho agora:** o painel salva ao sair de cada campo; um rascunho para testar antes de valer seria outra
   função, com fluxo próprio, se as clínicas pedirem.
