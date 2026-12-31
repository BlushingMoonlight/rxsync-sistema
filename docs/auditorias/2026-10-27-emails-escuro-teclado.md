# E-mails, escuro escolhido, app da Tela de Início e teclado (27/10/2026)

**Pedido do Jean:** conferir as quatro telas que o relatório de telas no celular
(`2026-10-27-telas-celular.md`) não tinha visto, e corrigir só o que estiver quebrado. As quatro são:
- os e-mails;
- o tema escuro escolhido pela pessoa;
- o painel aberto como app da Tela de Início;
- o teclado aberto nos formulários.

**Base:**
- `rxsync-sistema` b122385;
- `rxsync` 61cff4b.

## Resultado

| | O que | Resultado |
| --- | --- | --- |
| 1 | E-mails: 34 modelos montados com os dados de teste, em 360 e 600 px, como o Gmail e o Outlook do celular (sem `<head>` nem `<style>`) e no escuro do aplicativo | **ok** |
| 2 | Escuro escolhido (`data-tema="escuro"`): todas as telas da Central em 360 e 1280 px. O painel não tem tema escuro para escolher | **ok** |
| 3 | Painel como app da Tela de Início no iPhone (barra de baixo e entalhe) | **2 problemas, corrigidos** (`rxsync` #91) |
| 4 | Teclado aberto em cada formulário do site, do painel e da Central | **ok** |

## Como conferi e o que achei

**1. E-mails**
- **Como montei:** rodei os cenários do simulador dos workflows 04, 20 a 25 e 29 a 31 até o envio ao Resend (nada sai
  para a internet). Guardei o HTML de cada e-mail: 34 modelos diferentes. Eles cobrem:
  - os do banco, pela moldura da P12: entrar, código, convite da equipe, senha, cancelamento, acesso bloqueado e o e-mail
    da Central;
  - os dos workflows: contratação, teste grátis, onboarding, conexão, ambiente de teste, jornada do teste, pagamento,
    atraso, cancelamento e envio das conversas.
- **Os que não têm cenário até o envio:** a cobrança do 30, a suspensão e a reativação do 31, a troca de plano do 24 e
  alguns do 25. Esses eu conferi pelo código, com a mesma busca dos itens abaixo.
- **O que conferi:**
  - nenhum estoura 360 ou 600 px;
  - nenhum tem letra menor que 12 px;
  - nenhum depende de `<style>`, `flex`, `grid`, `position` ou largura fixa grande;
  - a única imagem é o logo (`assets/email/rxsync-email.png`, que existe);
  - os links levam a `/painel/`, `conectar.html`, `onboarding.html`, `teste.html`, `conta-excluir.html`, aos Termos e ao
    pagamento.
- **No escuro do aplicativo** (simulado com o escurecimento forçado do Chromium, que inverte como o Gmail do Android):
  o texto inverte, o botão verde-petróleo mantém o texto branco e o logo continua visível. Foto em
  `docs/front/fotos/emails-360-claro-e-escuro.png`.
- **Um link vazio:** no cenário do 23, o link do ambiente de teste saiu `teste.html?token=` porque o código vem da caixa
  do chat, criada na hora (no simulador, vazia). Na produção ele existe. Não conta.

**2. Escuro escolhido pela pessoa**
- **Central:** gravei a escolha "escuro" e passei por todas as telas em 360 e 1280 px (99 fotos), com as conferências do
  `central_telas.mjs`: contraste de 4,5:1, letra, ícones e rolagem. Tudo passou. O único bloco que fica claro no escuro é
  o QR code do WhatsApp, que precisa ser branco para a câmera ler.
- **Um aviso:** o `central_telas.mjs`, no tema "escuro", só põe o aparelho no escuro. Desde que a Central fica clara de
  propósito, ele tira duas vezes as fotos do claro. O `central_acoes.mjs` confere só que a escolha liga e desliga o
  escuro, sem medir as telas. Não mexi nos testes: a conferência das telas no escuro foi feita aqui.
- **Painel:** não tem botão de tema; o `data-tema="escuro"` só existe nele porque vem do `tokens.css`. Não há o que
  conferir.

**3. Painel como app da Tela de Início**
- **Como simulei:** o Playwright não simula o entalhe nem a barra de baixo. Por isso servi o painel com os valores do
  iPhone no lugar de `env(safe-area-inset-*)`:
  - em pé, 34 px embaixo; em cima é zero, porque o painel não muda o estilo da barra de status, e aí o iPhone desenha o
    app abaixo dela;
  - deitado, 59 px de cada lado e 21 px embaixo.

  Depois medi quais botões e campos presos na tela caem nessas áreas.
- **Problemas** (fotos de antes e depois, com a área coberta em vermelho: `docs/front/fotos/painel-app-*.png`):
  1. **A conversa do assistente de gestão:** o campo "Pergunte ou peça algo" e o "Enviar" ficavam embaixo da barra do
     iPhone. Agora a conversa respeita as áreas de baixo e dos lados.
  2. **Com o iPhone deitado:** o trilho da esquerda (Hoje, Agenda, Pacientes, Assistente, Conta) ficava embaixo do
     entalhe, e os botões do topo à direita, colados na outra borda. Agora o trilho e o conteúdo se afastam dos lados, e
     o aviso rápido também.
- **O que já estava certo:** o topo, a barra de baixo, as folhas e o botão fixo de salvar.

**4. Teclado aberto**
- **Como simulei:** uma tela de 360 × 380 px (o resto é o teclado). Em cada campo: tocar, deixar a página rolar até ele
  e conferir se ele fica à vista, sem nada fixo por cima. Rolei de dois jeitos: o mínimo e centralizando.
- **O que passou:**
  - **site:** a página inicial (mini teste e contato), os 5 passos da contratação, o onboarding, o ambiente de teste e a
    exclusão da conta;
  - **painel:** todas as telas com campos, a folha da nova consulta e a conversa do assistente;
  - **Central:** todas as telas, com as janelas.
- **Casos de borda que não contam:**
  - Só rolando o mínimo, a barra fixa "Continuar" da contratação e do onboarding cobre o campo digitado, e a janela
    "Trocar o plano" da Central deixa campos atrás dos botões dela. Isso só aconteceria num navegador que encolhe a
    página com o teclado **e** não rola o campo até o meio. O Chrome do Android e o Safari não encolhem a página (a barra
    fica atrás do teclado) e centralizam o campo quando precisam rolar. Centralizando, tudo fica à vista.
  - No painel, o teclado esconde a barra de baixo e o botão fixo enquanto se digita (`body.teclado`), de propósito; eles
    voltam quando o teclado fecha.

## O que foi corrigido (`rxsync` #91)

Só o CSS do painel (`painel/fonte/estilo.css`, montado com o `painel_montar.mjs`). Em quem não tem entalhe, os valores
de `env()` são zero e nada muda.

| Onde | Mudança |
| --- | --- |
| `.painel-chat` (a conversa do assistente) | espaço das áreas de baixo e dos lados |
| `.trilho` e `.casca`, de 768 px para cima | somam a área do lado esquerdo; a casca, também a do direito |
| `.rapida` (o aviso rápido), de 768 px para cima | se afasta dos lados |

Nenhum SQL, workflow, texto ou decisão nova. Nada vai para a #203.

**Testes antes do PR:** `verificar_site.mjs` tudo certo (39 páginas); `testes_tela.mjs` 32 de 32 no Chrome e 32 de 32 com `NAVEGADOR=webkit`; `verificar.mjs` tudo certo.

## O que conferir no iPhone e no iPad depois do Merge

1. **No iPhone, com o painel na Tela de Início:** abra a conversa do assistente de gestão (ícone de balão no topo). O
   campo e o "Enviar" ficam acima da barra de baixo.
2. **No iPhone deitado:** os botões do trilho da esquerda ficam inteiros, fora do entalhe.
3. **No iPad:** o painel continua igual a antes.
