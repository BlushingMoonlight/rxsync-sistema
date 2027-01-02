# O cadastro progressivo: a pesquisa de design, o encaixe e a prancheta

<!-- caminhos-antigos: começo (documento de trabalho: cita os caminhos da proposta, que só existem depois do código; DEC-208) -->

**O que é:** o desenho das telas do cadastro progressivo (o PR CP-1 do
[plano](../planos/2026-12-05-cadastro-progressivo.md)): criar a conta, o código no e-mail, o mínimo de 3 perguntas, o
conectar o WhatsApp, o painel no dia 1 e o pagar. O caminho é o do ADR 0004 do documento Padrões da operação e do
[método](metodo.md): o fluxo já aprovado no plano, o encaixe e a pesquisa de design (este documento), a prancheta em HTML
e, só com o ok do Jean, o código. É para o Jean (que aprova pelas fotos) e para as sessões dos PRs CP-2 a CP-5.

**Estado:** a pesquisa e a prancheta saíram, e o Jean aprovou as fotos e respondeu as questões da seção 7 com as
sugestões em 05/12/2026 (DEC-270). O fluxo é o da
seção 2 do plano, aprovado pelo Jean com todas as sugestões das Q-CP-1 a Q-CP-6: só o código no e-mail no começo (o
Google fica para um PR depois); o cadastro parado antes da conta é apagado 12 meses depois da última mudança (DEC-539; eram 30 dias);
o teste continua sem cartão; a primeira resposta real é a primeira conversa com paciente respondida pela assistente,
fora os números da clínica; as duas bases na Política. O código é o CP-2 em diante: o CP-2 saiu (DEC-280), e o CP-4,
o D6, saiu antes do CP-3 (DEC-283), com as diferenças da seção 5; o CP-3, o D1 a D4, saiu depois (DEC-285,
`sql/138`).

**A prancheta** (saiu do repositório do site quando o código ficou pronto): `_pranchetas/cadastro.html` no `rxsync-website` (a pasta começa com "_", então o GitHub Pages não a publica),
com o `tokens.css` e o estilo do painel (`painel/fonte/estilo.css`): nenhuma cor, tamanho ou peso novo; as poucas regras
próprias da prancheta só usam os tokens. As fotos são do `scripts/fotos/prancheta_fotos.mjs` de lá e ficam em
[`fotos/cadastro/`](fotos/cadastro/). A clínica, as pessoas, os e-mails e os telefones são inventados.

## 1. O fluxo e os toques

O fluxo inteiro, o que muda de lugar e por quê estão nas seções 2 e 3 do [plano](../planos/2026-12-05-cadastro-progressivo.md).
Aqui, só o que a prancheta mostra:

```mermaid
flowchart LR
  S[Site: Começar 7 dias grátis] --> D1[D1 Criar a conta<br/>nome, e-mail, WhatsApp da clínica,<br/>aceite; caixa opcional]
  D1 --> D2[D2 Código no e-mail]
  D1 -. número ou e-mail já com conta .-> D1J[Entrar na conta]
  D2 -->|conta criada, teste grátis| D3[D3 Sobre a clínica<br/>nome, o que atende, quem atende,<br/>duração, endereço e horários,<br/>responsável técnico numa dobra;<br/>guardado campo a campo]
  D3 --> TST[Veja a assistente responder, DEC-580<br/>a conversa de teste, noutra aba] -->|Continuar ou Agora não| AG{Agenda, DEC-395<br/>As consultas já marcadas}
  AG -->|preciso lançar| LAN[Lance as consultas já marcadas<br/>por arquivo, uma por uma ou por fotos]
  LAN -->|Conectar o WhatsApp, em toda tela| AG
  AG -->|quero conectar agora, DEC-579:<br/>a marcação desliga| D4N
  AG -->|agenda vazia ou já lancei| D4N[D4 Conectar o WhatsApp<br/>Qual número vai atender os pacientes?<br/>o do cadastro ou outro]
  D4N -->|Pedir o código| D4[o código para o número escolhido:<br/>de números no celular,<br/>QR no computador]
  D4 -. Trocar o número .-> D4N
  ANT([cadastro antigo, DEC-301:<br/>e-mail do 21 ou página antiga]) -->|Entrar no painel,<br/>código no e-mail| D3
  ANT -. já mandou o onboarding .-> D4N
  D4 --> D4C[Conectando] --> D4OK[No ar] --> D5[D5 Hoje, dia 1<br/>o próximo passo]
  D4OK -. marcação desligada .-> LIG[Hoje: a assistente ainda<br/>não marca consultas] -->|Ligar a marcação,<br/>agenda pronta| D5
  D4C -. não conectou .-> D4E[O motivo e<br/>Pedir um código novo]
  D5 -->|dias 1 a 5, um assunto por vez| D5L[O pedido em contexto<br/>em Precisa de você]
  D5 -->|Conta › Plano e pagamento| D6[D6 Escolher o plano e pagar<br/>CPF ou CNPJ, CEP, titular]
```

**Toques, no celular, do "Começar 7 dias grátis" à assistente no ar:** 3 telas com 1 ação principal cada (D1 "Criar a
conta", D3 "Continuar", D4 "Copiar o código" ou o QR), mais o "Pedir o código" do D4 (a pergunta do número, DEC-310: 1
toque com o número do cadastro; com outro número, 1 toque em "Outro número", o número digitado e o "Pedir o código"),
mais o código do e-mail (D2, colado ou preenchido pelo teclado) e
o que se faz no próprio WhatsApp. Hoje são 5 passos, o formulário do onboarding e o `conectar.html`. Do Hoje ao próximo
passo em contexto, 1 toque; do Hoje ao pagar, 2 (a linha do estado leva a Conta › Assinatura e WhatsApp › Plano e pagamento, e de lá
"Escolher o plano").

**Desde o CP-5 (DEC-301):** o D3 continua com 1 ação principal ("Continuar"), com 3 campos a mais (o responsável
técnico, o registro no conselho e a declaração; e o WhatsApp da clínica só no cadastro antigo sem o número). Quem está
no meio do cadastro antigo chega pelo e-mail ou pela página antiga em 2 toques até a entrada ("Entrar no painel" e o
código do e-mail) e cai direto no passo em que parou. O próximo assunto em contexto fica a 1 toque do Hoje.

**Uma ação principal por tela** (regra 1): D1 "Criar a conta"; D2 "Confirmar"; D3 "Continuar"; D4 "Copiar o código" (no
celular) ou nenhuma (no computador, a ação é apontar a câmera); D4 não conectou: "Pedir um código novo"; D4 no ar: "Ir
para o painel"; D5 a do próximo passo; D6 "Ir para o pagamento". O resto é link. Desde a DEC-310, o D4 começa pela pergunta do número, com a
ação principal "Pedir o código".

## 2. O encaixe

| Quadro | Onde entra | Molde | O que muda na árvore |
| --- | --- | --- | --- |
| D1 Criar a conta | o `contratar.html` do site, que deixa de ter 5 passos (CP-3) | página de venda não; folha de uma coisa só, como a entrada do painel | o "Planos" do site leva ao contratar sem `?plano=`; o plano só aparece no D6 |
| D2 Código no e-mail | a mesma página, segundo estado | o mesmo | — |
| D3 Sobre a clínica | o painel, logo depois da conta (a sessão já aberta pelo código) | F (passos: Conta, Clínica, WhatsApp) | tela nova de primeiro acesso; depois de feita, os campos vivem onde já estão (Assistente e Agenda › Ajustes da agenda) |
| A conversa de teste (DEC-580) | o painel, ainda no passo 2 do molde F | F | "Veja a assistente responder": "Testar a assistente" ou "Agora não" |
| Agenda (DEC-395) | o painel, passo 3 do molde F, antes do número | F (passos: Conta, Clínica, Agenda, WhatsApp) | "As consultas já marcadas": lançar antes (sem conectar), conectar agora com a marcação desligada (DEC-579), já lancei ou a agenda está vazia; uma ação principal, "Continuar" |
| D4 Conectar o WhatsApp | o painel, passo 4 do molde F | F | a mesma lógica de Conta › Assinatura e WhatsApp › WhatsApp da clínica (o código de números no celular, o QR no computador, DEC-251), no primeiro acesso; o `conectar.html` deixa de ser o caminho da clínica nova. Desde a DEC-310, o D4 começa pela pergunta "Qual número vai atender os pacientes?" (o WhatsApp do cadastro como sugestão, ou "Outro número"), e o código sai para o número escolhido, que vira o WhatsApp da clínica; "Trocar o número" volta à pergunta |
| D5 Hoje, dia 1 | Hoje (molde A) | A | os "Primeiros passos" ganham o próximo assunto em contexto; o pedido da assistente entra em "Precisa de você" (CP-5) |
| D6 Pagar | Conta › Assinatura e WhatsApp › Plano e pagamento › "Escolher o plano" | F (uma página) | o plano, o CPF ou CNPJ, o CEP e o titular saem do contratar e vêm para cá (CP-4) |

**Nomes do dicionário** ([painel-novo.md](../mapa/painel-novo.md), seção 2): "Teste grátis", "Assistente", "Nome da
clínica", "Horários de atendimento", "Agenda › Ajustes da agenda", "Precisa de você", "Conta › Plano e pagamento",
"Implantação completa", "WhatsApp da clínica". **Nomes novos** (entram no dicionário no CP-3): "Criar a conta" (o botão
do contratar novo), "Sobre a clínica" (o título do mínimo), "Conectar o WhatsApp" (o título do passo 3), "Escolher o
plano" (o botão e o título do pagar), "Copiar o código", "Pedir um código novo", "Preciso de ajuda".

**Os estados:** cada quadro tem o normal e o erro (D1, D2, D3, D4, D6); o vazio aparece no D3 (os campos sem resposta) e
no D5 (nenhuma consulta e nada pendente no dia 1). O erro segue a entrada do painel (DEC-203): uma mensagem só, logo
acima do botão, com fundo, ícone e palavra, e cada campo diz o que falta.

**Textos (UX writing), na linguagem do CFM:** nada de "melhor", "garante", "100%" nem promessa de tempo ou resultado.
O D1 diz o que acontece ("São 4 passos: a conta, a clínica, a agenda e o WhatsApp"), não quanto tempo leva. O D3 lembra o que já
vem ligado: "a assistente não dá orientação de saúde, indica o atendimento de emergência em urgência e diz que é uma
assistente virtual quando perguntam" (os padrões seguros do plano, seção 2).

## 3. A pesquisa de design

Feita em 05/12/2026, sobre a pesquisa do orquestrador ("Peça pouco, conecte o WhatsApp primeiro", 04/12/2026, que já
cobre o Zuko, a CXL, o Userpilot, a ChartMogul, a iClinic, a Simples Dental, a Kommo, a LGPD e o Asaas). Aqui fica só o
que decide o desenho. As de fornecedor estão marcadas.

### 3.1 Pedir pouco e na hora certa

| O que | Fonte (data) | O que isso muda aqui |
| --- | --- | --- |
| Pedir a conta cedo faz o pedido parecer um peso; o certo é deixar para o momento em que ela tem função | Baymard, "Delayed account creation" (vista em 05/12/2026) | o plano, o CPF ou CNPJ e o endereço vão ao D6, quando a clínica decide pagar |
| Uma linha dizendo para que serve o campo diminui a desconfiança | Baymard, citada pela Amazon Pay, "How forcing sign-ups drives down sales" (vista em 05/12/2026; fornecedor) | cada campo do D1, D3 e D6 tem a dica de para que serve ("É nele que a assistente vai atender"; "É o que vai na nota fiscal") |
| Explicar o campo vale mais que só cortar campos: tirar campos às cegas baixou a conversão | CXL, "Reduce form fields" (na pesquisa do orquestrador, 04/12/2026) | as 4 coisas do D1 ficam, com a dica; o "Seu nome completo" vira "Seu nome" |
| Começar com o e-mail e pedir o resto depois, quando a pessoa vê o benefício (o perfil progressivo) | Descope, "Progressive profiling" (vista em 05/12/2026; fornecedor) | o D5 pede um assunto por vez, quando a assistente precisa (CP-5) |
| Conectar a ferramenta principal (a agenda) logo depois da conta, antes de qualquer ajuste | Calendly, fluxo de onboarding catalogado pela Lazyweb ([sem data], visto em 05/12/2026) | o D4 vem logo depois do mínimo; no RXSync, a ferramenta é o WhatsApp |

### 3.2 O código no e-mail no lugar da senha

| O que | Fonte (data) | O que isso muda aqui |
| --- | --- | --- |
| A conta sem senha entra sempre por código ou link; o código do e-mail custa a troca de app, e o e-mail pode atrasar ou cair no spam; não obrigar a criar senha | NN/g, "Passwordless Accounts" (Raluca Budiu, 25/06/2023) | o D2 diz "Olhe o spam", mostra o e-mail e tem "Corrigir o e-mail"; a senha vira opção depois (Q-CP1-1) |
| O login por e-mail aceita o link ou o código colado no "Enter code" | Linear, "Login methods" (vista em 05/12/2026) e o changelog de 18/05/2020 (fornecedor) | o e-mail do código pode levar também um link que confirma no mesmo aparelho (Q-CP1-2) |
| O código: título "Confira", o rótulo "Código", aceitar espaço e traço, um link "Não chegou?", o código anterior continua valendo até vencer, 15 minutos, e um aviso para cada erro (errado, vencido, dígitos de menos) | GOV.UK Design System, "Confirm a phone number" e "Confirm an email address" (vistas em 05/12/2026) | o D2 e o D2 com erro: "Confira o seu e-mail", "Código do e-mail", vale por 15 minutos, "Mandar outro código" e a mensagem que diz o que fazer |
| Um campo só, `type="text"`, `inputmode="numeric"`, `autocomplete="one-time-code"`; as caixinhas de um dígito quebram o preencher automático, o colar e o leitor de tela | web.dev, "SMS OTP form best practices" (vista em 05/12/2026); Chrome for Developers, a mesma guia | o D2 tem um campo só, como a entrada do painel já faz |
| O código precisa poder ser colado; as caixinhas que recebem só um dígito no colar não passam | W3C, WCAG 2.2, "Understanding 3.3.8 Accessible Authentication (Minimum)" (vista em 05/12/2026) | idem; o D4 tem "Copiar o código" pelo mesmo motivo, no sentido inverso |
| Reenviar sem confundir: esperar um pouco antes de liberar o reenvio, e o envio automático quando o tamanho do código fecha | Visa Design System, "One-time passcode" e WorkOS, "UX best practices for MFA" (vistas em 05/12/2026; fornecedores) | "Reenviar em 0:42" no D2; o confirmar sozinho com 6 dígitos fica para o código (CP-3), com o botão sempre à mostra |

### 3.3 Conectar o WhatsApp logo no começo

| O que | Fonte (data) | O que isso muda aqui |
| --- | --- | --- |
| Conectar um aparelho: no celular principal, Aparelhos conectados › Conectar um aparelho, e ler o QR do outro aparelho; o WhatsApp pode pedir a biometria | WhatsApp, Central de Ajuda, "Como conectar um aparelho" (vista em 05/12/2026) | os 3 passos do D4 no computador, com os nomes que o WhatsApp mostra |
| Em vez do QR, o número de telefone e um código de 8 caracteres digitado no celular | WhatsApp, blog "One WhatsApp account now across multiple phones" (25/04/2023) e a Central de Ajuda, "Como conectar um aparelho com o número de telefone" (vista em 05/12/2026) | no celular da clínica, o D4 mostra o código de 8 letras e números (o QR não se lê na própria tela), como o painel já faz desde a DEC-251 |
| O código de pareamento é alvo de golpe: alguém pede o código para conectar o número dele | relatos de suporte (Whapi, "Couldn't link device", [sem data], visto em 05/12/2026; fornecedor) | a linha "Ninguém da RXSync pede este código" no D4 |
| O código vence; quando o WhatsApp recusa, o mais comum é o código velho | idem | o D4 com erro diz o motivo ("O código venceu") e a ação é "Pedir um código novo" |

### 3.4 Aplicado ao RXSync, sem copiar

- **O número do D1 é o da clínica**, não o pessoal (hoje o contratar pede o pessoal e diz que "não é o número que a
  assistente vai atender"). É o número que a assistente atende e o que a Maria usa na retomada; o celular pessoal do
  dono entra depois, em contexto, nos contatos (Q-CP1-3). **Na prática (o caso de 07/12/2026, DEC-310),** quem cria a
  conta pode dar o celular pessoal: por isso o D4 pergunta, antes do código, qual número vai atender, com o do D1 como
  sugestão; o escolhido vira o WhatsApp da clínica e conta para o teste grátis, e o do D1 fica como o contato de quem
  criou a conta.
- **Um aceite só** no D1, que junta os Termos, o Acordo de Tratamento de Dados (Anexo II) e a Política; hoje são duas
  caixas, mais a de novidades (Q-CP1-4).
- **O teste grátis começa no D4**, quando a assistente entra no ar, como hoje ("os 7 dias contam a partir do dia em que
  a assistente entrar no ar"); o D5 mostra até quando vai.

## 4. As fotos

Em 390 px (celular) e 1024 px (iPad deitado e computador). As do "antes" são do `contratar.html` de hoje, com o servidor
simulado e sem o aviso de cookies (a página inteira; no celular, o "Continuar" fixo aparece no meio da foto); as do
"depois", da prancheta.

| Tela | 390 px | 1024 px |
| --- | --- | --- |
| Antes · o contratar de hoje, resumido | [foto](fotos/cadastro/antes-390.webp) | [foto](fotos/cadastro/antes-1024.webp) |
| Antes · passo 1, o plano | [foto](fotos/cadastro/antes-passo1-390.webp) | [foto](fotos/cadastro/antes-passo1-1024.webp) |
| Antes · passo 2, quem vamos atender | [foto](fotos/cadastro/antes-passo2-390.webp) | [foto](fotos/cadastro/antes-passo2-1024.webp) |
| Antes · passo 3, o faturamento | [foto](fotos/cadastro/antes-passo3-390.webp) | [foto](fotos/cadastro/antes-passo3-1024.webp) |
| D1 · Criar a conta | [foto](fotos/cadastro/d1-390.webp) | [foto](fotos/cadastro/d1-1024.webp) |
| D1 · Erro | [foto](fotos/cadastro/d1-erro-390.webp) | [foto](fotos/cadastro/d1-erro-1024.webp) |
| D1 · O número já tem conta | [foto](fotos/cadastro/d1-ja-390.webp) | [foto](fotos/cadastro/d1-ja-1024.webp) |
| D2 · O código no e-mail | [foto](fotos/cadastro/d2-390.webp) | [foto](fotos/cadastro/d2-1024.webp) |
| D2 · Código errado | [foto](fotos/cadastro/d2-erro-390.webp) | [foto](fotos/cadastro/d2-erro-1024.webp) |
| D3 · Sobre a clínica | [foto](fotos/cadastro/d3-390.webp) | [foto](fotos/cadastro/d3-1024.webp) |
| D3 · Vazio e erro | [foto](fotos/cadastro/d3-erro-390.webp) | [foto](fotos/cadastro/d3-erro-1024.webp) |
| D4 · Conectar no celular (código de números) | [foto](fotos/cadastro/d4-390.webp) | [foto](fotos/cadastro/d4-1024.webp) |
| D4 · Conectar no computador (QR) | [foto](fotos/cadastro/d4-pc-390.webp) | [foto](fotos/cadastro/d4-pc-1024.webp) |
| D4 · Conectando | [foto](fotos/cadastro/d4-conectando-390.webp) | [foto](fotos/cadastro/d4-conectando-1024.webp) |
| D4 · No ar | [foto](fotos/cadastro/d4-ok-390.webp) | [foto](fotos/cadastro/d4-ok-1024.webp) |
| D4 · Não conectou | [foto](fotos/cadastro/d4-erro-390.webp) | [foto](fotos/cadastro/d4-erro-1024.webp) |
| D5 · Hoje, dia 1 | [foto](fotos/cadastro/d5-390.webp) | [foto](fotos/cadastro/d5-1024.webp) |
| D5 · O pedido em contexto | [foto](fotos/cadastro/d5-lacuna-390.webp) | [foto](fotos/cadastro/d5-lacuna-1024.webp) |
| D6 · Escolher o plano e pagar | [foto](fotos/cadastro/d6-390.webp) | [foto](fotos/cadastro/d6-1024.webp) |
| D6 · CNPJ não encontrado | [foto](fotos/cadastro/d6-erro-390.webp) | [foto](fotos/cadastro/d6-erro-1024.webp) |

Conferido em 05/12/2026, a 390 e 1024 px: nada rola para o lado e nenhum texto cortado; alvos de 44 px; cores, tamanhos
e pesos só do `tokens.css` e do estilo do painel; sem sombra de cartão nem degradê. A 1024 px, o D5 aparece sem o menu
lateral do painel, que não muda; o QR do D4 é uma ilustração. As fotos de 820 px e do escuro saem no PR do código.

## 5. O que muda quando o código vier

| PR | O quê (resumo; o detalhe está na seção 4 do plano) |
| --- | --- |
| CP-2 (`rxsync-sistema`) | o SQL e o 20: a conta nasce do D1 (nome, e-mail, WhatsApp da clínica, o aceite com a versão, a hora, o IP e o navegador), em "Em teste", sem plano e com o Gestão liberado; o código do e-mail (6 dígitos, 15 minutos, o reenvio com espera, o limite de tentativas); um teste por número de WhatsApp; o mínimo grava no lugar das respostas do onboarding; os eventos do código pedido e usado |
| CP-3 (`rxsync-website` e `rxsync-sistema`) | **saiu** (DEC-285, `sql/138`): o contratar novo (D1 e D2) e o painel com o D3 e o D4 no primeiro acesso; o dicionário com os nomes novos (seção 2); a lista de caminhos gravada de novo; a Política |
| CP-4 (`rxsync-sistema` e `rxsync-website`) | **saiu** (DEC-283, `sql/137`): o D6 em Conta › Plano e pagamento: o plano, o CPF ou CNPJ com a consulta pública, o CEP, o número, o titular e a Implantação completa; a cobrança no Asaas só daí. Diferenças da prancheta: três ciclos (os do contratar de hoje), a primeira cobrança no último dia do teste (como o 30 já faz, Q-CP4-1, DEC-284) e o botão só depois do go-live (Q-CP4-2) |
| CP-5 (`rxsync-sistema` e `rxsync-website`) | **saiu** (DEC-301, `sql/151`): o D3 ganha o responsável técnico (o nome, o registro no conselho e a declaração, a cláusula 9.2) e, ao cadastro antigo sem o número, o WhatsApp da clínica; o D5 mostra nos "Primeiros passos" uma linha "Próximo passo" com o primeiro assunto que falta, na ordem da seção 3 do plano (1 toque até a tela onde ele mora); o cadastro antigo entra no D3 ou no D4, no passo em que parou (sem o "‹ Sobre a clínica" para quem mandou o onboarding); o 21 libera o painel; o `onboarding.html` e o `conectar.html` só levam ao painel. Fica para um PR com o 10: o pedido da assistente em "Precisa de você" quando ela não soube responder (a foto d5-lacuna) |

## 6. O que fica de fora deste desenho

- A entrada pelo Google (decidida para um PR depois, com a Política).
- A retomada de quem parou (CP-6) e a medição (CP-7): não têm tela nova para a clínica.
- O `conectar.html` e o `onboarding.html` saíram no CP-5 (DEC-301): só levam ao painel, e quem estava no meio do fluxo
  antigo segue no primeiro acesso, no passo em que parou.

## 7. Questões do Jean (respondidas em 05/12/2026 com as sugestões, DEC-270)

- **Q-CP1-1:** sem senha na criação, como a clínica entra no painel depois? Hoje a entrada é o e-mail, a senha e o
  código (DEC-097). Sugestão: **o e-mail e o código, sem senha**, com "Lembrar este aparelho" como hoje; criar uma senha
  fica opcional, numa linha nova em Conta.
- **Q-CP1-2:** o e-mail do código leva também um link que confirma sozinho no mesmo aparelho? Sugestão: **só o código no
  começo** (o link abre no aparelho em que a pessoa toca, nem sempre o do cadastro); o link num PR depois, se o código
  pedido e não usado for alto.
- **Q-CP1-3 (confirmação):** o fluxo aprovado (DEC-265) já pede no D1 o WhatsApp que a assistente vai atender; confirma
  que é o da clínica, e não o pessoal do dono, como hoje? Sugestão: **sim, o da clínica** (é o número que importa para o teste e para a trava de um teste por número); o celular
  do dono entra em contexto, nos contatos.
- **Q-CP1-4:** o D1 tem um aceite só, juntando os Termos, o Acordo de Tratamento de Dados (Anexo II) e a Política, e a
  caixa dos e-mails de novidades (DEC-183) sai do cadastro? O aceite só já está no fluxo aprovado (DEC-265); a parte
  nova é a caixa de novidades, que, se sair, vira DEC nova no lugar da DEC-183. Sugestão: **sim às duas** (a prova do aceite guarda a versão
  de cada um dos três; a de novidades vai para Conta, desmarcada).
- **Q-CP1-5:** o mínimo (D3) é uma tela com as 3 perguntas ou uma pergunta por tela? Sugestão: **uma tela** (3 campos
  curtos cabem em menos de 2 telas de rolagem no celular; uma por tela somaria 2 toques).
- **Q-CP1-6:** quem toca em "Escolher o plano" e paga antes do fim do teste: a primeira cobrança vence na hora ou no fim
  dos 7 dias? Sugestão: **no fim do teste**, e o D6 diz a data da primeira cobrança antes do botão.
- **Q-CP1-7:** quando o WhatsApp do D1 já fez um teste, a tela diz só "Não deu para começar um teste novo com este
  WhatsApp", sem confirmar que o número é de cliente (a quem digitar o número de outra pessoa)? Sugestão: **sim**, e o
  texto final entra no CP-2.
