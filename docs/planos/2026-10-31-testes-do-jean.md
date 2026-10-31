# RXSync: plano dos testes do Jean (31/10/2026)

Versão 1, de 31/10/2026. Issue: #225. Este arquivo é a fonte única do plano, no mesmo formato do
[`docs/front/plano.md`](../front/plano.md): começo (o roteiro e as regras), meio (os 28 itens, conferidos no código) e
fim (os PRs em ordem, o que o Jean confere em cada um, e o bloco do que depende dele).

Conferido no código em 31/10/2026: `rxsync` 6d7525e e `rxsync-sistema` 604b5c3. Próximo SQL livre: **080**. Próxima
decisão: **DEC-174**. Os números de SQL e de DEC abaixo são os previstos; se outro PR entrar antes, cada PR usa o próximo
livre e corrige este arquivo.

## Andamento

Um PR por sessão do Claude Code, nesta ordem. A sessão marca o PR aqui, dentro do PR do `rxsync-sistema` da mesma etapa
(ou num commit no próximo, quando a etapa só tem PR do `rxsync`).

- [ ] **PR 0 · Este plano** (`rxsync-sistema`): só este arquivo; a Issue #225 entra no índice da #89.
- [ ] **Etapa 1 · Página inicial** (só site): PR 1 (`rxsync`) e PR 2 (`rxsync-sistema`, mapa). Itens 1 a 12.
- [ ] **Etapa 2 · Atendimento e IAs** (só servidor): PR 3 (`rxsync-sistema`). Itens 25 e 24 (parte do servidor).
- [ ] **Etapa 3 · Onboarding e primeiro acesso**: PR 4 (`rxsync-sistema`) e PR 5 (`rxsync`). Itens 18 a 22 e 24 (tela do painel).
- [ ] **Etapa 4 · Central de avisos, entrada e app**: PR 6 (`rxsync-sistema`) e PR 7 (`rxsync`). Itens 26, 27, 28 e 24 (tela da Central).
- [ ] **Etapa 5 · Implantação completa, contratação e documentos**: PR 8 (`rxsync-sistema`) e PR 9 (`rxsync`). Itens 13, 14, 15 e o fim do Telegram.
- [ ] **Etapa 6 · Asaas em produção**: PR 10 (`rxsync-sistema`). Item 16 (resolve a #66).
- [ ] **Etapa 7 · Tour guiado**: PR 11 (`rxsync-sistema`) e PR 12 (`rxsync`). Item 23.
- [ ] **Item 17** (data de vencimento da mensalidade): espera a explicação do Jean; ver "Item 17" abaixo.

**São 12 PRs de código, mais este.** Nenhuma Issue nova: o andamento fica aqui e na #225. O item 25 já tem Issue
própria (#224) e o item 16 também (#66): o PR 3 resolve a #224 e o PR 10 resolve a #66.

## Roteiro para o Claude Code (comece aqui)

**Para o Jean, em cada conversa nova:** escreva só *"Siga o roteiro do `docs/planos/2026-10-31-testes-do-jean.md` e
faça o próximo PR."* Antes das etapas 2 a 7 o Claude pede a cópia nova do n8n (commit em `.github/backup-agora` na
`main`, a exceção do `CLAUDE.md`) e espera o `[backup]` chegar.

**Regras de cada sessão** (as mesmas do rebranding, ajustadas):

1. Leia antes o `CLAUDE.md` dos dois repositórios e este arquivo inteiro. Faça **só o próximo PR não marcado**, inteiro.
2. **Escopo fechado.** Cada PR tem a lista do que entra, na tabela "Os PRs". Tudo da lista entra; nada fora dela.
3. **Nada sobra.** O que aparecer no meio do trabalho e couber no PR entra nele. O que não couber vai para a seção
   "O que fica fora, e por quê" deste arquivo, no mesmo PR. Nunca abra PR extra nem Issue nova.
4. **Correção é no mesmo PR**, antes do Merge. Se quebrar depois do Merge, reverte-se o PR e refaz-se certo.
5. Quando este arquivo e o código discordarem sobre um **fato**, vale o código: corrija este arquivo no mesmo PR. Sobre
   uma **decisão**, vale este arquivo e as decisões do Jean.
6. Sempre: DEC-153 (nada do Dr. André: `demo/drandrepontes/`, workflow 42, tabelas `demo_*` e o
   `rxsync-enterprise-evoluir` não mudam), a P9 (sem promessa absoluta nem número que não se prove), o
   Âncora e a P12 (cores e tamanhos só no `assets/ancora/tokens.css`, branco, Inter, títulos do site em Figtree, pesos
   até 600, sem sombra de cartão, sem degradê), DEC-003 (servidor primeiro, aceitando o jeito novo e o antigo), DEC-122
   (`SET LOCAL` no começo de todo SQL) e a regra dos caminhos (#219: todo "X › Y" escrito existe como toque; mudou um
   caminho, grava-se a lista no `rxsync` e copia-se para cá).
7. PR em português, no modelo do repositório, com fotos (390 px e 1024 px) quando houver tela e "o que o Jean confere"
   em até 5 linhas. Rode o `verificar.mjs`, o `verificar_site.mjs` e os testes antes de abrir.
8. No fim: marque o PR em "Andamento" e diga ao Jean, em até 3 linhas, o link de cada PR e a ordem do Merge.

---

# Os 28 itens

Cada item: **onde está**, **o que causa**, **como corrigir**, **repositório, workflows e SQL**, **depende de** (decisão
ou passo manual do Jean) e em que PR entra. "Conferido" = lido no código; "a confirmar" = só um teste mostra.

## Site (página inicial, no celular)

Tudo em `rxsync/index.html` (estilos no próprio arquivo, depois o `assets/ancora/site.css`). Fotos tiradas em 390 px
para conferir.

### 1. "Assistente virtual para clínicas e consultórios" grande e desalinhado
- **Onde:** `index.html`, `.selo` (linha 950 e o estilo na 77): pílula com borda, sombra e ponto, 14 px, que ocupa a
  largura inteira no celular e quebra em duas linhas nos telefones de 360 px, com o ponto desalinhado da segunda linha.
- **Causa:** a pílula é `inline-flex` com texto longo; no celular ela vira quase um botão e briga com o título.
- **Correção:** virar um rótulo simples (o mesmo `.eyebrow` das outras seções: texto de 14 px, peso 600, cor da marca,
  sem pílula, sem sombra e sem ponto), numa linha só em 360 px ("Assistente virtual para clínicas" no celular, se não
  couber; o texto inteiro no iPad e no computador).
- **PR 1.** Sem decisão.

### 2. Botões de mais de uma linha desalinhados (conferir todos)
- **Onde:** `.btn` (linha 35) com `white-space: nowrap`; abaixo de 560 px vira `white-space: normal` (linha 83). Os
  botões herdam a altura de linha do corpo (1,6) e a seta (`svg.ic`) fica ao lado do texto. Quando o texto quebra, as
  duas linhas ficam espaçadas, e a seta fica no meio da altura, longe do texto. A regra da linha 84 só encolhe o
  `padding` em 360 px.
- **Botões afetados:** "Testar 7 dias grátis, sem cartão" (topo), "Começar 7 dias grátis no Essencial" (calculadora),
  "Começar 7 dias grátis" (como funciona, teste ao vivo, final), os dos planos e os do menu.
- **Correção:** uma regra só para todo `.btn`: `line-height: 1.25`, `padding` vertical de 10 px, `text-wrap: balance`,
  seta com `flex-shrink: 0`; texto centrado. Encurtar o que quebra sem precisar ("Começar no Essencial" na
  calculadora). Um teste novo no `site_celular.mjs`: em 360, 390 e 430 px, todo botão visível tem texto e seta centrados
  verticalmente (diferença de até 2 px) e nenhum passa de 2 linhas.
- **PR 1.** Sem decisão.

### 3. "Já sou cliente: entrar no painel" grande demais
- **Onde:** menu do celular (linha 939).
- **Correção:** "Entrar no painel" (o mesmo nome do link do topo no computador passa a ser "Entrar", com o ícone).
- **PR 1.** Sem decisão.

### 4. "Começar grátis" no topo não fica centralizado
- **Onde:** `.topo-cta` (linha 925): `.btn-sm` (40 px) dentro do topo, mas o `site.css` força `min-height: 44px` em todo
  botão; abaixo de 560 px o texto pode quebrar (regra do item 2) e, com a letra do iPhone, o texto encosta embaixo.
- **Correção:** o botão do topo sempre numa linha (`white-space: nowrap`), 44 px de altura com `line-height: 1`, e a
  mesma regra do item 2. Conferido pela foto em 360 e 390 px.
- **PR 1.** Sem decisão.

### 5. Tirar a barra de baixo ("Começar 7 dias grátis")
- **Onde:** `.barra-m` (`#barraM`, linha 1657; estilo na 493; o JavaScript "CABEÇALHO E BARRA FIXA NO CELULAR").
- **Correção:** sai a barra, o estilo, o código e o `data-origem="barra_mobile"`; o "Começar grátis" do topo continua
  aparecendo depois que o botão do título sai da tela. O botão do chat volta a ficar sozinho no canto. O
  `site_celular.mjs` deixa de procurar a barra.
- **PR 1.** Sem decisão.

### 6. O celular com a conversa sumiu
- **Onde:** `@media (max-width: 767px) { .hero .palco, .hero .legenda-mock { display: none; } }` (linha 568). Foi tirado
  de propósito na revisão da P7 de 26/10 (`docs/auditorias/2026-10-26-landing-page.md`: "no celular, o celular
  ilustrativo sai"), para a primeira tela ter uma chamada só.
- **Correção:** volta no celular **abaixo** dos botões e das duas linhas de "✓" (a primeira tela continua com uma
  chamada só), com altura menor (cerca de 440 px em 390 px). As mensagens uma embaixo da outra, cada uma com o
  "digitando…" antes da resposta da assistente e uma pausa curta antes da do paciente. Mais rápido: o roteiro de hoje
  (`[250, 1200, 1000, 1400]` ms) passa para cerca de `[200, 700, 500, 800]` ms, a conversa inteira em menos de 3
  segundos. Com "reduzir movimento", as 4 mensagens aparecem prontas, sem animação.
- **Risco:** o teste ao vivo desce cerca de 450 px no celular. A medição de cliques do GA (`data-origem`) mostra se caiu.
- **PR 1.** Decisão: a DEC-174 registra a volta do celular ilustrativo (muda o que a P7 decidiu). **Depende do Jean:**
  D1 (aceitar que o teste ao vivo fique mais abaixo).

### 7. Mais vida no topo
- **Onde:** `.hero` (linha 73; o Âncora tirou os degradês na linha 532).
- **Correção:** dois efeitos leves, sem biblioteca:
  1. **digitação** na parte verde do título ("mesmo quando a recepção está ocupada."): o texto inteiro já vem no HTML
     (o Google e os leitores de tela leem tudo); só o desenho das letras aparece em sequência, em até 1,5 s, uma vez;
  2. **fundo que reage ao dedo ou ao mouse:** uma grade de pontos pequenos em cinza claro (`--borda`) atrás do topo; os
     pontos perto do dedo ou do mouse ficam um pouco mais escuros (cor da marca, bem clara) e se afastam alguns pixels.
     Sem degradê nem mancha de cor (P12). Desenhado num `canvas` só quando o topo está na tela, parado quando a aba
     some, e desligado com "reduzir movimento" (fica a grade parada).
- Tudo junto em menos de 3 s e sem atrasar a primeira pintura (o `canvas` começa depois do `load`). O
  `site_celular.mjs` confere que, com "reduzir movimento", nada anima.
- **PR 1.** Sem decisão (o Jean confere pela foto e no iPad).

### 8. O celular da seção "Para você" fora do centro
- **Onde:** `.zap-dono` (linha 269): `width: min(330px, 92%); margin: -40px 0 0 auto`, isto é, encostado à direita e
  por cima do painel ilustrativo, de propósito, para o computador.
- **Correção:** no celular e no iPad em pé, `margin: 16px auto 0` (centrado, sem sobrepor); no computador, continua
  como está.
- **PR 1.** Sem decisão.

### 9. "✓ 7 dias grátis, sem cartão" não alinha com as linhas de baixo
- **Onde:** `.planos-rodape` (linha 345), embaixo dos planos (não é a tabela "Compare os planos", que fica logo acima):
  `display: flex; flex-wrap: wrap; justify-content: center`. A primeira frase é curta e fica centralizada sozinha; as
  outras, longas, ocupam a linha inteira, e as marcas "✓" ficam em colunas diferentes.
- **Correção:** virar uma lista (`ul`) alinhada à esquerda, uma frase por linha, com as marcas na mesma coluna, no
  celular; no computador, duas colunas alinhadas.
- **PR 1** (o texto "Troca de plano pelo painel, sem nova implantação" muda no PR 9, item 13).

### 10. Tirar "No plano mensal, há também a implantação de R$ 999, uma vez só."
- **Onde:** calculadora, `index.html` linha 1148 (`.calc-res .comp`).
- **Correção:** sai a frase. **PR 1** (já pode sair antes do item 13).

### 11. Botão do chat (Chatwoot)
- **Onde:** `assets/consentimento.js` e `assets/css/consentimento.css`. Antes de abrir, o site mostra **um botão
  próprio** (`.rxc-chat`, redondo, 52 px, cor da marca, ícone de balão de traço; no computador, com "Fale com a gente").
  Ao tocar, o site baixa o Chatwoot (`app.rxsync.com.br/packs/js/sdk.js`) e, quando ele fica pronto, **apaga o botão
  próprio** e o Chatwoot mostra o botão dele (outra cor, a do widget configurado no Chatwoot; 64 px; outro ícone). Por
  isso o botão muda depois de abrir e fechar.
- **Por que demora:** o chat só começa a baixar no toque (DEC-112: nada do Chatwoot antes do pedido, para não gravar
  nada no aparelho sem motivo). O tempo é o do `sdk.js` mais o da janela do chat.
- **Correção:**
  1. o botão próprio fica **igual ao do Chatwoot**: mesmo tamanho (64 px), mesmo ícone (o balão cheio do Chatwoot,
     desenhado em SVG no próprio site), mesma posição; a cor é a mesma nos dois (a da marca, `#0A5148`), e o Chatwoot
     passa a usar a mesma cor (ver "Depende" abaixo). Assim, antes e depois de abrir, é o mesmo botão;
  2. algo discreto que chama a atenção: um ponto pequeno na cor de "ok" no canto do botão e, uma vez por visita, depois
     de 12 s na página, um balão curto ao lado ("Dúvidas? Fale com a gente"), que some sozinho em 6 s ou ao tocar. Com
     "reduzir movimento", o balão aparece sem animação;
  3. mais rápido sem quebrar a DEC-112: `preconnect` ao `app.rxsync.com.br` e o `sdk.js` baixado (sem rodar) quando a
     página fica parada (`requestIdleCallback`), o que não grava nada no aparelho; o chat começa no `pointerdown` em vez
     do `click`. Com o aviso de "carregando" no próprio botão.
- **Repositório:** `rxsync` (os dois arquivos; a Política não muda: o chat continua só no toque).
- **Depende do Jean:** passo manual M1 (a cor do widget no Chatwoot). **PR 1.**

### 12. "52.970.673 LUAN DUARTE CAVALHEIRO" no site
- **Todos os lugares (conferido):**
  - `index.html`: rodapé (linha 1651) e os dados estruturados para o Google (`legalName`, linha 601);
  - os guias: o `guias/_fonte/molde.html` (linha 109) e, montados dele, `guias/index.html` e os 6 guias publicados;
  - `privacidade.html` (seção 1, linha 95);
  - os Termos v1 a v7 (`termos/2026-10-v1.html` a `v7`, a qualificação das partes);
  - fora do site: os e-mails (workflows 20 a 25, 30 e 31 e o `sql/064`) e o `onboarding.html` mostram só "RXSync
    Tecnologia e Automação em Saúde — CNPJ 52.970.673/0001-78", sem o nome; as cobranças do Asaas mostram o nome da
    conta do Asaas (a razão social).
- **O que a lei pede (Decreto 7.962/2013, art. 2º; conferir no texto oficial):** o site que vende pela internet mostra,
  "em local de destaque e de fácil visualização", (I) o **nome empresarial** e o número no CNPJ, e (II) o **endereço
  físico e eletrônico** e o que mais for preciso para localizar e contatar o fornecedor. Para o MEI, o nome empresarial
  é formado pelo número do CNPJ e pelo nome civil do titular, e não se escolhe (conferir com o contador). Ou seja: hoje,
  **o nome precisa aparecer**; e **falta o endereço físico** (o site diz só "Florianópolis/SC"), o que a lei também pede.
- **Opções:**
  - **A (recomendada agora):** manter o nome (é exigido), mas numa linha própria e menor no rodapé ("Razão social:
    … · CNPJ … · endereço"), tirar dos dados estruturados para o Google (a lei não pede ali, e ali ele vira o nome
    que aparece na busca) e **acrescentar o endereço** (pode ser um endereço comercial ou fiscal, não precisa ser o da
    casa);
  - **B (depois, com o contador):** sair do MEI para ME (empresa individual ou sociedade limitada unipessoal) com um
    nome empresarial próprio (ex.: "RXSync Tecnologia Ltda."); aí o nome civil sai de tudo (site, Termos, Asaas). Muda o
    CNPJ ou o enquadramento, os Termos (v9) e a conta do Asaas;
  - **C:** não mudar nada (fica faltando o endereço).
- **Repositório:** `rxsync` (rodapé, dados estruturados, molde dos guias e os guias montados de novo; a Política e os
  Termos só mudam na opção B ou se o endereço entrar neles, e aí mudam a versão e a data). O DEC-004 muda (o nome do CNPJ
  continua nos documentos legais; só a forma de mostrar no site muda).
- **Depende do Jean:** D2 (A, B ou C) e, na A, o endereço (M2). Entra no **PR 1** se o Jean decidir antes; se não,
  no PR 9. A regra "um PR por guia" vale para o texto dos guias; o rodapé vem do molde e muda em todos de uma vez (o
  `guias_telas.mjs` testa).

## Contratação e pagamento

### 13. Implantação de R$ 999 vira o serviço opcional "Implantação completa"
**O que é o serviço (proposta do texto):** fazemos as perguntas por vídeo ou WhatsApp, configuramos a assistente até
ficar do jeito do médico, conectamos o WhatsApp da clínica junto com ele, deixamos o painel pronto para entrar e damos
**1 ano de suporte direto no WhatsApp** para mudanças na configuração da assistente.

Dois ajustes de texto necessários (recomendação):
- **"entregamos login e senha":** a senha do painel é criada pela própria clínica, com o código que chega no e-mail
  (DEC-097; a RXSync nunca conhece a senha da clínica). O serviço diz "deixamos o painel pronto e acompanhamos a criação
  da senha", e não "entregamos a senha";
- **"qualquer mudança":** fica "mudanças na configuração da assistente (valores, horários, regras, mensagens)"; recurso
  novo continua fora. Sem promessa absoluta de prazo (P9): "respondemos em dias úteis".

**Tudo o que muda (conferido):**

| Onde | O que muda hoje | Depois |
| --- | --- | --- |
| Preços (`precos`, `sql/046`; `rx_precos`, `rx_taxa_implantacao`) e a cópia `rxsync/scripts/precos_oficiais.json` | `implantacao = 999`, obrigatória no mensal | a mesma chave vira o preço do serviço opcional (o valor continua R$ 999 até o Jean decidir outro, D3); nenhum preço escrito fora da tabela |
| Site, `index.html` | `preco-sub` dos dois planos ("implantação de R$ 999…"), a caixa "O que a implantação de R$ 999 inclui", as perguntas "Por que existe a implantação de R$ 999?", "o que acontece no fim do teste" ("e, no mensal, a implantação"), "como cancelo" (o anual "paga a implantação que foi isentada"), "Posso trocar de plano?" ("sem nova implantação"), "Na implantação, você define o que é urgência" (vira "Na configuração…"), o rodapé dos planos e os mesmos textos nos dados estruturados (FAQ) | planos sem taxa; uma caixa "Implantação completa (opcional)" com o que inclui e o preço; as perguntas reescritas; a saída antes do fim do anual cobra só a diferença para o mensal (D4) |
| `contratar.html` | o resumo e o valor (`valor_setup`) | uma caixa **desmarcada** "Quero a Implantação completa (R$ 999, uma vez só)", com o que inclui; o resumo mostra a soma só se marcada |
| Termos (v7: cláusulas 4.3, 4.5, 11.1 e o fim do teste) | taxa obrigatória no mensal, isenta no anual, cobrada 7 dias depois do go-live | **Termos v8**: a taxa sai; entra uma cláusula do serviço opcional (o que inclui, o ano de suporte, quando é cobrado, o direito de desistir); a saída do anual muda (D4). Para quem já é cliente: aviso de 30 dias, como a `termos_v7` (`sql/063`, J-44) |
| Política de Privacidade | cita "avisos de implantação" | v20 (junto com o item 14 e a saída do Telegram, item 26) |
| Workflow 20 (Cadastro) | `valor_setup = implantacao` no mensal | só se a caixa vier marcada (e aceita o pedido antigo sem a caixa, DEC-003) |
| Workflow 21 e 25 (teste grátis) | e-mails com a linha "Implantação, se continuar" | a linha só aparece para quem contratou o serviço |
| Workflow 30 (Cobrança Asaas) | "taxa avulsa" de implantação 7 dias depois do go-live; e-mail "Taxa de implantação"; aviso "Taxa de implantação recebida" | a cobrança avulsa só para quem contratou; nome "Implantação completa"; quando cobrar: D5 |
| Workflow 31 (Gestão de assinantes) | conta "em implantação" no resumo; a nota da taxa no cancelamento | só os textos; o estado `Em implantação` do cadastro continua (é a etapa, não a taxa) |
| Workflow 24 (Painel) | "Não há nova taxa de implantação (cláusula 4.5)" na troca de plano | sai a frase |
| Painel (`11_conta.js`) | "mais a taxa de implantação" em Conta › Plano e pagamento | mostra "Implantação completa: suporte no WhatsApp até dd/mm/aaaa" para quem contratou |
| Central (`04_hoje.js`, `05_clientes.js`, `06_telas.js`, `07_admin.js`) e o workflow 04 (`implantacao_isentar`) | isentar a taxa | a ficha mostra se a clínica contratou o serviço, até quando vai o suporte, e uma ação "Cobrar a Implantação completa" (para quem quiser depois) no lugar de "Isentar"; o Financeiro deixa de contar a taxa como receita prevista de todos |
| Prospecção (`sql/049` e `sql/058`, o prompt dos workflows 51 e 52) | "Implantação: no plano mensal, R$ 999, uma vez só" | "Implantação completa opcional" |
| Workflow 02 (textos dos avisos) | "Taxa de implantação" | "Implantação completa" |
| Decisões | DEC-164 (taxa mantida) | substituída por uma DEC nova (DEC-182) |
| Mapa | `planos.md`, `financeiro.md`, `clientes.md`, `site.md`, `funcionalidades.md`, `jornadas.md` | atualizados no PR 8 |

- **Banco:** `sql/083` acrescenta ao `cadastro` `implantacao_completa` (boolean) e `implantacao_suporte_ate` (date), com
  comentário por coluna, e atualiza as funções da prospecção e da Central.
- **Asaas:** só a cobrança avulsa, que passa a ser opcional; nada muda na assinatura.
- **Quem já pagou ou tem a taxa em aberto:** D6.
- **PR 8 e PR 9.** **Depende do Jean:** D3, D4, D5 e D6.

### 14. "Aceito receber e-mails com novidades e promoções"
- **Onde:** `contratar.html`, passo "Termos" (antes do "Confira suas respostas"); workflow 20 grava o cadastro.
- **Correção:** caixa **desmarcada**, separada do aceite dos Termos (consentimento livre e destacado, LGPD art. 8º;
  conferir no texto oficial). Grava `aceite_novidades` (boolean), `aceite_novidades_em` (quando), `aceite_novidades_texto`
  (o texto exato que a pessoa viu) e de onde veio (contratação). Mostra na Central, na ficha da clínica ("Aceita
  e-mails de novidades: sim, desde dd/mm/aaaa"), e um filtro em Clientes. Para tirar o consentimento tão fácil quanto deu:
  uma chave em Conta › Dados do contrato no painel e um link "não quero mais" em todo e-mail de novidade (quando
  houver e-mail de novidade; hoje não há). A Política (v20) troca "Não enviamos boletim promocional a clientes" por
  "só enviamos novidades e promoções a quem aceitou, e você pode sair quando quiser".
- **Repositório:** `rxsync` (`contratar.html`, painel, Central, Política v20) e `rxsync-sistema` (`sql/083`, workflow 20,
  as funções da Central e do painel).
- **PR 8 e PR 9.** Sem decisão (o texto da caixa é o do pedido do Jean).

### 15. "Contratação registrada" → "Pagamento confirmado" e o onboarding ali mesmo
- **Onde:** `contratar.html`, `#sucesso` e a função `aguardarLink`: a página pergunta ao workflow 30 (`/link-pagamento`)
  só **até o link ficar pronto** e para. Depois que a pessoa paga, na aba do Asaas, a página não fica sabendo. O link do
  formulário de configuração só sai por e-mail (workflow 21, depois do aviso de pagamento do Asaas no 30).
- **Correção:**
  1. a página continua perguntando depois de mostrar "Pagar agora" (a cada 5 s enquanto a aba está visível, até 30
     minutos, e de novo quando a pessoa volta para a aba);
  2. quando o 30 responde `pago`, a página troca para "Pagamento confirmado" e mostra o botão "Configurar a assistente
     agora", que abre o `onboarding.html?t=…` na mesma aba;
  3. **segurança:** o link do formulário não pode sair só com o `cliente_id` e o e-mail (que outra pessoa pode saber).
     O workflow 20 devolve, na resposta da contratação, uma chave aleatória de uso único (sorteada no banco; o banco
     guarda só o SHA-256 e ela vale 2 horas); a página guarda essa chave só na aba (`sessionStorage`) e a manda junto. O
     30 só devolve o link do formulário quando a chave confere. Sem a chave (outra aba, outro aparelho), continua "o
     link chegou no seu e-mail".
- **Repositório:** `rxsync` (`contratar.html`, teste `contratar_fluxo.mjs`) e `rxsync-sistema` (workflows 20, 21 e 30;
  `sql/083` com a coluna do resumo da chave e a função que confere).
- **PR 8 e PR 9.** Sem decisão.

### 16. Asaas: sair do sandbox para a produção
O código está pronto desde o `sql/062` (#66): o endereço vem da chave `asaas_ambiente` da Central (`rx_asaas_api()`, lida
pelos workflows 24, 25, 30 e 31). O que falta é do Jean, nesta ordem (com o PR 10 no fim):

1. **Conta de produção aprovada** no Asaas (`www.asaas.com`, com os documentos do CNPJ). Em *Minha conta › Integrações*,
   gere a **chave da API de produção** (começa com `$aact_prod_`). Guarde só no n8n: nunca em PR, Issue ou chat.
2. **n8n › Credentials › "Asaas Sandbox"**: cole a chave de produção no lugar da atual e salve (pode renomear para
   "Asaas"). Os 24 nós dos workflows 24, 25, 30 e 31 usam essa credencial; nenhum muda.
3. **Asaas (produção) › Integrações › Webhooks › Adicionar**: endereço
   `https://rxsync-n8n-e38038-187-127-49-110.sslip.io/webhook/asaas`, versão da API v3, eventos de **cobrança**
   (`PAYMENT_*`), e no "Token de autenticação" o **mesmo valor** da credencial "Asaas webhook" do n8n (n8n ›
   Credentials › "Asaas webhook", campo do valor). Ative a fila.
4. **Nota fiscal** (D7): se for emitir pelo Asaas, cadastre lá a inscrição municipal e o código de serviço que o
   contador indicar; o PR 10 liga o `NFSE.ativo` nos nós "Quem cobrar" e "Entender evento" do 30.
5. Avise no chat: o Claude abre o **PR 10** (`sql/084`): troca `asaas_ambiente` para `producao` e limpa as colunas
   `asaas_*` das clínicas de teste e da clínica de teste da cobrança (`cobranca_teste_cliente`), que não existem na
   produção. Depois do "Publicar" verde, a Central mostra "produção" em Financeiro.
6. **Teste real:** contrate um plano com o seu próprio cartão ou Pix, veja a cobrança chegar, pague, veja "Pagamento
   confirmado" (item 15) e o e-mail; depois cancele e peça a devolução pelo Asaas.

- **PR 10** (resolve a #66). **Depende do Jean:** M3 (passos 1 a 4) e D7.

### 17. "Data de vencimento da mensalidade" de uma cliente
- **[O JEAN EXPLICA DEPOIS].** O que existe hoje: a Central muda a data da próxima cobrança e o vencimento
  (`cobranca_proxima_data` e `cobranca_vencimento`, workflow 04 e pedidos ao Asaas pelo 31, DEC-064).
- **Quando o Jean explicar:** o Claude confere no código e acrescenta aqui o onde, a causa e a correção. Se for do
  financeiro, entra no PR 8 (ou no PR 10, se for só da produção do Asaas); se não couber em nenhum, vira uma etapa nova
  neste arquivo, com o PR dela. **Não fica sem destino.**

## Onboarding (link do e-mail)

Tudo no `rxsync/onboarding.html` (7 passos, molde F) e no workflow 22 (Receber onboarding), que grava no `cadastro`.

### 18. "Preços" em texto corrido; listas no modelo escrever › Adicionar › próximo
- **Onde:** passo 2 ("Atendimentos e valores"): `politica_precos` (texto livre de 1.500 letras), `formas_pagamento`
  (texto), `convenios_parcerias` (texto), `profissionais` (texto), `servicos` e `nao_oferecemos` (texto). A assistente
  (workflow 10) lê esses textos como estão.
- **Correção:**
  - **Tipos de consulta:** uma lista; cada linha com nome ("Primeira consulta"), duração em **hh:mm** (campo de hora,
    00:15 a 08:00) e valor em **R$ 0,00** (campo de dinheiro; "sem custo" e "depende do convênio" como opções). Botão
    "Adicionar" e a próxima linha; a primeira já vem aberta;
  - **Formas de pagamento:** opções para marcar (Pix, dinheiro, débito, crédito, boleto), com "crédito em até N vezes"
    quando marcar crédito, e uma observação curta;
  - **Convênios, quem atende, o que vocês atendem e o que não fazem:** listas no mesmo modelo (escrever › Adicionar ›
    próximo), uma coisa por linha;
  - aviso fixo: "Você pode acrescentar médicos e tipos de consulta depois, no painel, em Agenda › Horários › Médicos e
    tipos.";
  - o workflow 22 monta, a partir das listas, os mesmos textos de hoje (ex.: "Primeira consulta (1h): R$ 350,00"), para
    a assistente não mudar; guarda também as listas (`cadastro.onboarding_listas`, jsonb, `sql/081`); e, quando a
    "Agenda por médico" estiver liberada (Gestão e o teste grátis, DEC-166), cria os médicos de "Quem atende" e os tipos
    (`medicos`, `tipos_consulta` com `duracao_min` e `valor`). O primeiro tipo vira a duração padrão (`duracao_padrao_min`).
  - O "Confira suas respostas" mostra as listas como listas.
- **Repositório:** `rxsync` (`onboarding.html`, `onboarding_csp.mjs`) e `rxsync-sistema` (workflow 22, `sql/081`).
- **PR 4 e PR 5.** **Depende do Jean:** D8 (criar os médicos e tipos sozinho no Gestão, ou só guardar o texto).

### 19. "O que ela diz fora do horário" confunde
- **Onde:** passo 3, `mensagem_fora_horario` (linha 255). No servidor, o workflow 10 só usa esse texto quando o paciente
  **pede uma pessoa** fora do "horário da equipe" (`horario_humano`); fora disso, a assistente atende normalmente. O
  painel já chama certo: "Fora do horário da equipe", com a ajuda "O que ela diz quando o paciente pede uma pessoa fora
  desse horário".
- **Correção (recomendada: reescrever, não tirar, porque a assistente usa o texto):** sai do passo 3 e vai para o passo 6,
  logo depois de "Quando ela deve chamar uma pessoa", com o nome do painel ("Quando pedem uma pessoa fora do horário da
  equipe"), a ajuda "A assistente atende e marca consultas a qualquer hora. Isto é só para quando o paciente pedir para
  falar com alguém da equipe e não houver ninguém." e um texto já preenchido que a clínica pode mudar. O workflow 13 (a
  descrição da ferramenta que muda esse campo) usa o mesmo nome.
- **PR 4 e PR 5.** Sem decisão.

### 20. A página /conectar com design e logo diferentes
- **Onde:** `conectar.html`, linhas 38 a 47: cabeçalho escuro (`bg-primary-900`) com um quadrado em **degradê**
  (`from-primary-700 to-emerald-500`) e um ícone "activity" no lugar do logo, e "Conectar WhatsApp" embaixo. O
  `site.css` clareia parte disso, mas o degradê e o ícone ficam. O cartão ainda usa sombra e títulos com peso 800.
- **Correção:** o mesmo cabeçalho do `contratar.html` e do `onboarding.html` (branco, logo `assets/logo-rxsync.png`,
  "Passo 8 de 8" ou "Último passo"), o molde F, sem degradê, sombra nem peso acima de 600; o QR num cartão branco com
  borda; os botões no Âncora. O `verificar_site.mjs` passa a conferir as regras da P12 também no `conectar.html`.
- **PR 5.** Sem decisão.

### 21. Última etapa: conectar o WhatsApp **ou** ir ao painel criar a senha; o e-mail da senha
- **Onde:** `onboarding.html`, `#telaOk`: um botão só, "Conectar o WhatsApp agora".
- **Por que o e-mail da senha não chegou (conferido no código; a confirmar com o caso do Jean):** o painel só existe para
  a clínica depois que ela ganha o **token do painel** (`cadastro.token_autoedicao`), e esse token só é criado pelo
  **workflow 23**, quando a clínica abre o teste da assistente ou quando o WhatsApp conecta (go-live). Antes disso:
  - "Esqueci a senha" e "Criar senha" (`rx_painel_entrada`, `sql/051`, ação `senha_pedir`) procuram a clínica pelo
    e-mail **com o token preenchido**; sem o token, a resposta é a mesma de um e-mail desconhecido ("Se o e-mail for de
    uma clínica com painel, o código chega em instantes") e **nenhum e-mail sai**, de propósito, para não revelar quem é
    cliente;
  - o primeiro e-mail com o endereço do painel é o "Sua assistente está no ar" (23), que só sai no go-live.

  Então a clínica nova que não conecta o WhatsApp **não tem como criar a senha**. Para conferir no Adminer, antes do PR 4
  (sem mexer em nada): `SELECT cliente_id, status, token_autoedicao <> '' AS tem_painel FROM cadastro WHERE email = '<o e-mail usado no teste>';`
- **Correção:**
  - o workflow 22, ao receber o formulário, cria o token do painel e o dono (`rx_painel_dono`) e manda o e-mail "Crie a
    senha do seu painel" (moldura da P12, `sql/064`), com o link do painel;
  - a tela final do onboarding passa a ter dois caminhos: "Conectar o WhatsApp agora" (principal) e "Ir ao painel e criar
    a senha" (secundário), com uma frase: "O painel é onde você acompanha a agenda e muda o que a assistente responde.";
  - o teste de tela cobre a clínica que ainda não conectou: criar a senha funciona e o e-mail é pedido.
- **Repositório:** `rxsync` (`onboarding.html`) e `rxsync-sistema` (workflow 22; `sql/081` só se a função de e-mail
  precisar de texto novo).
- **PR 4 e PR 5.** Sem decisão.

## Painel

### 22. "Voltar para o WhatsApp" sem WhatsApp, e o aviso que não sai de Hoje
- **Onde (conferido):** painel `10_assistente.js` (`testar`, `voltarWhats`) e `03_casca.js` (`estadoAssistente`, faixa
  `faixaTeste` com o botão "Voltar"); workflow 23, ações `testar` e `whatsapp` (nó "Responder (não voltou)": "Não
  consegui voltar ao WhatsApp: ele não está conectado ou não há um WhatsApp anterior…"); o `atendendo_teste` que o
  workflow 24 manda ao abrir o painel (S1).
- **Causa:** o teste da assistente foi feito para quem **já está no ar**: abrir o teste tira a assistente do WhatsApp, e
  "Voltar" a devolve. Para quem **nunca conectou**, abrir o teste muda a caixa do Chatwoot para a de teste; "Voltar" não
  tem para onde voltar e o 23 responde erro; o `atendendo_teste` continua verdadeiro e a faixa "Atendendo só no teste"
  fica em Hoje para sempre, com um "Voltar" que só repete o erro.
- **Proposta (no fluxo e nos moldes do painel):**
  - **antes de conectar o WhatsApp, o teste não "tira" nada:** o 23 abre o teste sem pedir confirmação e marca que ele é
    de antes do go-live; o painel chama o botão de "Testar a assistente" e, enquanto o teste está aberto, o estado do alto
    diz "Testando · falta conectar o WhatsApp";
  - **a faixa de Hoje muda:** em vez de "Atendendo só no teste" + "Voltar", fica o cartão que já existe para quem não
    conectou ("Falta conectar o WhatsApp", molde A, "o que precisa de mim" no alto), com dois botões: "Conectar o
    WhatsApp" (principal, leva a Conta › WhatsApp da clínica) e "Testar de novo" (secundário). Nenhum "Voltar";
  - **o 23 nunca responde erro para quem não tem WhatsApp:** a ação `whatsapp` sem WhatsApp encerra o teste (a caixa de
    teste fica só para o link de teste), responde `ok` com "Teste encerrado. Ela começa a atender quando você conectar o
    WhatsApp." e o `atendendo_teste` passa a falso;
  - **depois do go-live, nada muda:** "Testar" com a confirmação de nível 2 e "Voltar a atender no WhatsApp".
  - Testes: `painel_p1.mjs` e um teste novo do caminho "nunca conectou → testar → Hoje" (Chrome e Safari).
- **Repositório:** `rxsync` (painel `03_casca.js`, `06_hoje.js`, `10_assistente.js`) e `rxsync-sistema` (workflows 23 e
  24; `docs/mapa/painel-novo.md`, seções dos estados).
- **PR 4 e PR 5.** Sem decisão (o Jean confere pelas fotos dos 3 estados antes do Merge).

### 23. Tour guiado na primeira vez em cada tela
- **Onde:** não existe. O painel está em 396 KB e o limite do `verificar_site.mjs` é 400 KB (sobram cerca de 4 KB).
- **Proposta:**
  - **o que é:** na primeira vez que a pessoa abre cada tela principal, um cartão pequeno aponta, uma de cada vez, as 2
    a 4 coisas mais importantes da tela (a área apontada ganha uma borda de 3 px na cor do foco; o resto não escurece).
    Botões: **Continuar** (próximo passo), **Ver depois** (fecha agora e mostra na próxima vez) e **Pular** (não mostra
    mais este tour). No fim de cada tela, "Entendi";
  - **ordem (o fluxo da clínica nova, `docs/mapa/jornadas.md`):** Hoje (o estado da assistente no alto, "Precisam de
    você", os números) → Agenda (abas, nova consulta, a consulta) → Agenda › Horários (horários e médicos e tipos) →
    Assistente (o que ela sabe, "Testar a assistente") → Pacientes → Conta (WhatsApp da clínica, Plano e pagamento,
    Equipe). A pessoa da equipe vê só as telas que pode usar;
  - **rever:** uma linha nova "Rever o tour" em Conta, ao lado de "O que mudou no painel" (caminho novo, gravado na
    lista de caminhos), e na busca;
  - **onde guarda:** por pessoa, no servidor, para valer em todos os aparelhos (`painel_usuarios.tour`, jsonb, `sql/085`,
    lido e gravado pela ação do workflow 29), com cópia no aparelho para abrir rápido;
  - **peso:** o tour fica num arquivo à parte (`painel/tour.js`, montado de `painel/fonte/tour/`), carregado só quando há
    tour para mostrar; o `index.html` do painel não cresce. A CSP do painel já aceita script do próprio site (`'self'`).
    O `verificar_site.mjs` passa a limitar também o arquivo à parte (D9);
  - com "reduzir movimento", sem animação; foco do teclado no cartão; "Esc" = "Ver depois".
  - **Antes do código:** o primeiro commit do PR 12 traz os textos de cada passo e as fotos (390, 820 e 1280 px) para o
    Jean aprovar, como no rebranding. O tour da Agenda › Horários usa o desenho que sair da #223 (se a #223 entrar antes)
    ou o de hoje (e a #223 atualiza o tour junto).
- **Repositório:** `rxsync` (painel, testes `painel_tour.mjs` no Chrome e no Safari, `painel_alcance.mjs`) e
  `rxsync-sistema` (`sql/085`, mapa `painel-novo.md`, catálogo).
- **PR 11 e PR 12.** **Depende do Jean:** D9 (arquivo à parte para o painel) e a aprovação dos textos no PR 12.

### 24. Asteriscos nas respostas da IA do painel (13) e da Central (06); o que elas sabem
- **Causa (conferida):**
  - **painel:** o prompt do 13 pede o negrito do WhatsApp (`*negrito*`), mas o modelo às vezes responde no Markdown
    (`**negrito**`, listas com `* `, títulos com `#`). O chat do painel (`12_chat.js`, `chatBalao`) só entende
    `*texto*`: com `**texto**`, sobram asteriscos soltos. No WhatsApp do dono acontece o mesmo;
  - **Central:** o prompt (`rx_central_ia_prompt`, `sql/061`) não diz nada sobre formato, e a tela (`10_assistente.js`)
    só trata listas no começo da linha; o negrito do Markdown aparece com os asteriscos.
- **Correção:**
  - **servidor (PR 3):** um nó "Limpar formatação" antes de responder, no 13 e no 06 (`**x**` → `*x*` no WhatsApp e no
    painel; `#` de título sai; `* ` e `- ` no começo da linha viram "• "; `_x_` fica só no WhatsApp); e uma regra de
    formato nos dois prompts (o do 06 em `sql/080`, `rx_central_ia_prompt` nova);
  - **telas (PR 5 e PR 7):** o chat do painel e o da Central aceitam `*x*` e `**x**` como negrito e nunca mostram
    asterisco solto (teste com as duas formas);
  - **o que elas sabem:** o prompt do 13 cita só "Agenda › Horários" e "Conta › Assistente de gestão". Ganha um parágrafo
    com os lugares do painel novo, tirados da lista de caminhos (`scripts/caminhos_validos.json`) e do dicionário de
    nomes (`docs/mapa/painel-novo.md`, seção 2), e a regra de nunca escrever um caminho que não esteja na lista. O 06
    ganha o mesmo para a Central (Clientes, Financeiro, Avisos, Crescimento, Mais › Segurança…). O `verificar.mjs` já
    acusa caminho inexistente no texto dos workflows e do SQL (#219) e vai conferir os dois prompts.
- **Repositório:** `rxsync-sistema` (workflows 13 e 06, `sql/080`) e `rxsync` (`painel/fonte/12_chat.js`,
  `central/fonte/10_assistente.js`).
- **PR 3** (servidor), **PR 5** (painel), **PR 7** (Central). Sem decisão.

## Atendimento

### 25. A assistente responde grupos (e status)
Já é a **#224** (P1), conferida em 29/10/2026. Resumo:
- **Onde:** workflow 23, nó "Criar instância" (sem `groupsIgnore`); workflow 10, nó "Mensagem nova do paciente?" (só
  confere `incoming` e conversa sem responsável); nada confere `@g.us` nem `status@broadcast`. O mesmo vale para a
  prospecção: o 54 cria as instâncias `prospec-` sem ignorar grupos e o 52 não filtra (a DEC-071 não muda: só o 54 usa a
  chave geral, e só nas `prospec-`).
- **Correção:**
  1. **na conexão:** o 23 cria a instância com `groupsIgnore: true` e `readStatus: false` (e `chatwootIgnoreJids` com
     grupos e status, se a versão da Evolution do servidor aceitar); o 54 faz o mesmo nas `prospec-`;
  2. **instâncias que já existem:** o 23 ganha uma rodada única (marca em `estado_workflows`, chave `23_grupos`) que chama
     `POST /settings/set/{instância}` com os grupos ignorados em cada clínica conectada; o resultado vai para a Central
     ("N instâncias ajustadas");
  3. **no atendimento (segunda trava):** o 10 para logo no começo toda conversa cujo contato termina em `@g.us`, é
     `status@broadcast` ou vem sem telefone (o identificador do contato no Chatwoot); o 52 faz o mesmo;
  4. cenários novos no simulador (`10_grupo`, `10_status`, `52_grupo`).
- **Repositório:** `rxsync-sistema` (workflows 10, 23, 52 e 54; mapa `atendimento.md`, `marketing.md`; DEC-176).
- **PR 3.** **Passo do Jean depois (M4):** o teste da #224 (o número de teste num grupo: a mensagem do grupo não recebe
  resposta; a direta, sim). Antes do PR 3, conferir no Chatwoot se já existe conversa de grupo em alguma caixa (a #224
  pede; isso diz se a Evolution do servidor já ignora grupos).

## Central e avisos

### 26. Nada mais pelo Telegram: tudo na Central, numa central de avisos
- **O que vai pelo Telegram hoje (conferido):**
  - **workflow 02** (`/notificar` e `/notificar-github`): 7 robôs por assunto (Vendas, Clientes, Financeiro, Alertas,
    Suporte, Painel, Sistema), um de reserva e os 2 da AVX. Quem chama o `/notificar`: 00, 03, 10, 12, 20, 23, 24, 25,
    27, 29, 30, 31, 40, 41, 43, 53 e 54. Na Central, o 02 grava só a categoria, o tipo e a clínica, **sem o texto**
    (DEC-055); a tela Avisos diz "o que passou pelo Telegram, sem o texto";
  - **workflow 01** (falhas): 2 robôs; a Central grava só o workflow, o nó e a execução (DEC-056);
  - **workflow 04** (Central): o **código de entrada** de 6 dígitos (DEC-062) e os avisos de entrada, bloqueio, senha,
    chaves e edições (DEC-059);
  - a fila de avisos da prospecção (Central › Prospecção: "avisos esperando o Telegram", mandados pelo 54).
- **Correção (a central de avisos):**
  - **guardar o texto** do aviso na Central (no lugar do Telegram), com os mesmos cuidados: o que hoje não vai ao
    Telegram continua não indo (nada de dado de paciente; e-mail recebido só com o domínio, DEC-154; a falha sem a
    mensagem de erro, DEC-056). Guardado por **90 dias** (o workflow 03 já apaga `central_avisos` em 90 dias) e apagado
    antes se o Jean apagar. Isso substitui a DEC-055 (D10);
  - **tela Avisos** (a que já existe em Análise, mesmo design da Central): lista com o mais novo no alto, agrupada por
    dia; filtros por assunto (os 7 de hoje, mais Entradas da Central e AVX); "não lidos" em destaque e o número no menu;
    tocar abre o aviso inteiro, com o botão para a clínica citada; "Marcar todos como lidos", "Apagar" (um) e "Apagar os
    lidos" (com confirmação de nível 2); busca pelo texto. "Últimos avisos" em Hoje continua, com os não lidos;
  - **sem Telegram como reserva:** quando gravar na Central falhar, o 02 e o 01 mandam um e-mail curto ao Jean (Resend,
    só "Falha ao gravar um aviso na Central", sem o texto);
  - **notificação no aparelho** (item 27) para cada aviso, com o assunto escolhido pelo Jean em Mais › Segurança
    (novo: "Notificações"), sem dado pessoal no texto da notificação ("Clientes: 1 aviso novo");
  - **AVX:** os avisos do formulário da AVX (workflow 41, DEC-128) entram na Central com o assunto "AVX" até a #180;
  - todos os textos dos workflows e da Central que dizem "Telegram" mudam (inclusive "esperando o Telegram" da
    prospecção e o R-11 da #220, no 12).
- **A nova forma de entrar na Central (o código hoje vai pelo Telegram, DEC-062):**
  - **recomendada: código do app autenticador (TOTP)**, conferido no próprio banco (o `pgcrypto` já faz o HMAC-SHA1 do
    padrão; nada sai do servidor e nenhum canal de mensagem é preciso). O app pode ser o **Senhas** do próprio iPad
    (iPadOS 17 ou mais novo: ele guarda códigos de verificação) ou outro autenticador. Entra-se com e-mail + senha + o
    código de 6 dígitos que o app mostra; "Lembrar este aparelho" (DEC-109) continua igual. Na ativação, o Jean recebe
    **10 códigos de recuperação** de uso único (o banco guarda só o resumo), para o dia em que perder o aparelho;
  - "Esqueci a senha" passa a pedir o código do app (ou um código de recuperação), e não o do Telegram;
  - **transição sem ficar trancado do lado de fora:** o PR 6 acrescenta o TOTP sem tirar o Telegram; o Jean entra como
    hoje, ativa em Mais › Segurança (lê o QR com o app, digita um código para confirmar, guarda os códigos de
    recuperação) e, a partir daí, o banco **nunca mais** manda código pelo Telegram. O PR 8 tira os nós do Telegram de
    vez (01, 02 e 04);
  - **descartadas:** código por e-mail (o e-mail é o mesmo canal do "Esqueci a senha" e do usuário: um e-mail invadido
    abriria a Central) e a volta do Face ID (saiu pela DEC-109).
  - Substitui a DEC-062 e a parte de Telegram da DEC-059 (os avisos de entrada vão para a Central, assunto "Entradas").
- **Depois do PR 8, o Jean apaga** a credencial "Telegram account" (e as dos robôs) no n8n e os robôs no `@BotFather`
  (M5). A Política v20 (PR 9) tira o Telegram da lista de quem trata dados; os Termos v8, da tabela de suboperadores.
- **Repositório:** `rxsync-sistema` (`sql/082`: colunas `texto`, `lido_em` e `apagado_em` em `central_avisos`,
  `central_acesso.totp_*`, a tabela `central_recuperacao`, as funções; workflows 01, 02, 03, 04, 12, 41, 53, 54 e os
  textos dos demais; mapa `central.md`, `sistema.md`, `central-design.md`; DEC-179 e DEC-180) e `rxsync` (Central:
  Avisos, Mais › Segurança, entrada; testes `central_telas.mjs`, `central_lembrar.mjs`).
- **PR 6, PR 7 e PR 8.** **Depende do Jean:** D10 (guardar o texto 90 dias), D11 (TOTP com o app Senhas), M5.

### 27. Notificações no app instalado da Central
- **O que funciona no iPad (iPadOS 16.4 ou mais novo):** notificação de site (Web Push) **só no app instalado** na Tela
  de Início, aberto pelo ícone; o pedido de permissão só pode sair de um toque da pessoa (um botão "Ativar
  notificações"); as notificações aparecem na tela bloqueada e na Central de Notificações, com som, e o número no ícone
  (`setAppBadge`) também funciona. Não funciona: no Safari comum (fora do app instalado), em aba privada, e para de
  funcionar se o app for removido da Tela de Início (aí é preciso ativar de novo). O Foco do iPad pode silenciar.
- **Precisa mudar o servidor? Sim:**
  - um **service worker** da Central (`central/sw.js`, no próprio site; a CSP da Central ganha `worker-src 'self'`);
  - um par de chaves **VAPID** (gerado uma vez pelo n8n com o Web Crypto e guardado em `config_segredos`, a parte privada
    só lá);
  - uma tabela `central_push` com a inscrição de cada aparelho (endereço do serviço da Apple e as chaves públicas dele),
    apagada em "Sair" e em "Sair de todos";
  - o envio, no 02 e no 01, pelo Web Crypto do n8n (assinatura ES256 e cifra do conteúdo, sem `require`, DEC-108) para o
    endereço da Apple (`web.push.apple.com`); se o Web Crypto não estiver no n8n do servidor, o envio não quebra o aviso
    (fica só na Central) e a Saúde do sistema mostra "notificações paradas". A confirmar no servidor: se o 00 já avisou
    "Web Crypto indisponível" alguma vez (a marca fica em `estado_workflows`, `00_aviso`);
  - nenhum serviço novo pago, nenhuma conta da Apple.
- **Repositório:** `rxsync-sistema` (`sql/082`, workflows 01 e 02; DEC-181) e `rxsync` (Central: `sw.js`, Mais ›
  Segurança › Notificações, CSP em `scripts/csp.mjs`).
- **PR 6 e PR 7.** **Passo do Jean (M6):** instalar a Central no iPad (item 28) e tocar em "Ativar notificações".

### 28. Central e painel sugerem instalar o app e ativar as notificações
- **Onde:** os dois já têm manifest ("Adicionar à Tela de Início"), mas nenhum avisa.
- **Correção:**
  - **um cartão discreto** (não uma janela), no alto de Hoje, só no navegador (não aparece no app já instalado,
    conferido por `display-mode: standalone` e `navigator.standalone`), com "Instalar" e "Agora não" (some por 30 dias);
  - **no iPad e no iPhone (não há aviso automático), o passo a passo, com desenhos simples:**
    1. abra o painel (ou a Central) no **Safari**;
    2. toque no botão **Compartilhar** (o quadrado com a seta para cima, no alto da tela);
    3. role e toque em **"Adicionar à Tela de Início"**;
    4. toque em **"Adicionar"**;
    5. feche o Safari e abra pelo **ícone novo** da Tela de Início;
    6. dentro do app, toque em **"Ativar notificações"** e depois em **"Permitir"**.

    No Chrome do Android e do computador, "Instalar" chama o aviso do próprio navegador.
  - **notificações no painel:** só para "Precisam de você" (paciente pediu uma pessoa ou teve urgência; hoje vai só ao
    WhatsApp de avisos), por pessoa, ligadas em Conta (linha nova "Notificações neste aparelho"). O envio sai do
    workflow 10 quando o chamado é criado (mesmo esquema do item 27, tabela `painel_push`). Texto sem dado de paciente
    ("Um paciente precisa de você").
  - **peso do painel:** instalar e notificações também vão num arquivo à parte (`painel/app.js`) e no `painel/sw.js`;
    o `index.html` do painel não cresce (D9).
- **Repositório:** `rxsync` (painel e Central) e `rxsync-sistema` (`sql/082`: `painel_push`; workflow 10; workflow 29
  para gravar a inscrição; mapa `painel-novo.md`).
- **PR 6 e PR 7.** **Depende do Jean:** D12 (notificações no painel só para "Precisam de você").

---

# Os PRs, em ordem

Merge sempre na ordem da tabela. Quando a etapa tem PR nos dois repositórios, o do servidor (`rxsync-sistema`) entra
primeiro e aceita o jeito novo e o antigo (DEC-003); o do site só depois do "Publicar" verde (SQL) e do n8n importado.

| PR | Repositório | Itens | O que entra | Workflows e SQL | O que o Jean confere (até 5 linhas) |
| --- | --- | --- | --- | --- | --- |
| **0** | `rxsync-sistema` | todos | Este plano e a Issue #225 no índice da #89 | — | Lê o bloco "Depende do Jean" e responde as decisões |
| **1** | `rxsync` | 1 a 11 (e 12, se decidido) | Página inicial no celular: rótulo, botões, menu, topo, sem barra, celular com a conversa, efeitos do topo, "Para você", lista dos planos, calculadora, botão do chat; rodapé e dados estruturados (item 12, opção A); `site_celular.mjs` | — | No iPhone e no iPad: topo, botões de duas linhas, a conversa, o chat (abrir, fechar, mesmo botão), o rodapé; "reduzir movimento" ligado não anima |
| **2** | `rxsync-sistema` | 1 a 12 | Mapa (`site.md`, `funcionalidades.md` 1.01), DEC-174 (página inicial) e, se o item 12 mudar, DEC-175 (substitui parte da DEC-004) | — | Merge **depois** do PR 1 |
| **3** | `rxsync-sistema` | 25, 24 (servidor) | Grupos e status ignorados na conexão e no atendimento (resolve a #224); limpeza de formato e conhecimento dos lugares nos assistentes 13 e 06; simulador | 10, 13, 06, 23, 52, 54; `sql/080` | Teste da #224 no grupo (M4); perguntar no chat do painel e no WhatsApp do dono algo com lista: sem asteriscos |
| **4** | `rxsync-sistema` | 18, 19, 21, 22 (servidor) | Listas do onboarding (texto para a assistente, médicos e tipos), o "fora do horário da equipe", o painel criado no fim do onboarding com o e-mail "Crie a senha", o teste antes de conectar sem erro | 22, 23, 24, 13 (descrição do campo); `sql/081` | "Publicar" verde; depois, junto com o PR 5 |
| **5** | `rxsync` | 18 a 22, 24 (painel) | `onboarding.html` (listas, tela final com dois caminhos), `conectar.html` no Âncora, painel (estado e Hoje antes de conectar, chat sem asteriscos), testes | — | Com uma contratação de teste: preencher com listas, ir ao painel sem conectar, criar a senha (o e-mail chega), testar a assistente, Hoje sem "Voltar" quebrado, abrir o /conectar |
| **6** | `rxsync-sistema` | 26, 27, 28 (servidor) | Avisos com texto na Central, entrada pelo app autenticador (com o Telegram ainda como caminho até a ativação), notificações (VAPID, inscrições, envio), "Precisam de você" no painel | 01, 02, 03, 04, 10, 12, 29, 41, 53, 54 e os textos dos que citam o Telegram; `sql/082` | "Publicar" verde; depois, junto com o PR 7 |
| **7** | `rxsync` | 26, 27, 28, 24 (Central) | Central: Avisos nova, Mais › Segurança (app autenticador, códigos de recuperação, notificações), cartão "Instalar"; painel: "Instalar" e notificações (arquivos à parte), `sw.js`, CSP | — | Ativar o app autenticador (M7) e guardar os 10 códigos; instalar a Central e o painel no iPad e ativar as notificações (M6); um aviso de teste chega como notificação |
| **8** | `rxsync-sistema` | 13, 14, 15, fim do Telegram | Implantação completa opcional, consentimento de e-mails, "Pagamento confirmado" com a chave de uso único, Termos v8 (chave `termos_v8` e o e-mail de 30 dias, como o `sql/063`), sai o Telegram dos 01, 02 e 04 | 02, 04, 20, 21, 24, 25, 30, 31, 51, 52 (prompt pelo SQL); `sql/083` | Só depois do M7 (sem ele, a Central fica sem entrada). "Publicar" verde; depois, junto com o PR 9 |
| **9** | `rxsync` | 13, 14, 15 (e 12, se ficou para cá) | `index.html` (planos e Dúvidas), `contratar.html` (duas caixas, "Pagamento confirmado"), Termos v8, Política v20, painel (Plano e pagamento, faixa dos Termos v8), Central (ficha), `precos_oficiais.json`, testes | — | Contratar no sandbox com e sem a Implantação completa e com e sem os e-mails; pagar e ver "Pagamento confirmado" e o botão; a ficha na Central; depois, ligar a `termos_v8` (M8) e apagar o Telegram (M5) |
| **10** | `rxsync-sistema` | 16 | `asaas_ambiente = producao`, limpeza das colunas `asaas_*` das clínicas de teste, nota fiscal se decidida (resolve a #66) | 30 (só `NFSE.ativo`, se D7 = sim); `sql/084` | Só depois do M3. Teste real (passo 6 do item 16) |
| **11** | `rxsync-sistema` | 23 (servidor) | Onde o tour fica guardado por pessoa e as ações de ler e gravar | `sql/085` (função do 29) | "Publicar" verde; depois, junto com o PR 12 |
| **12** | `rxsync` | 23 | Tour (arquivo à parte), "Rever o tour" em Conta, testes no Chrome e no Safari. **Primeiro commit: textos e fotos para aprovar** | — | Aprovar os textos no PR; depois, abrir cada tela pela primeira vez, "Ver depois", "Pular" e "Rever o tour" |

Em todos os PRs do `rxsync` que mudam uma página do site ou do painel, o mapa vai no PR do `rxsync-sistema` da mesma
etapa (no PR 2, para a etapa 1). Mudou um caminho do painel ou da Central (PRs 5, 7 e 12): a lista de caminhos é gravada
no `rxsync` e copiada para cá no PR da mesma etapa.

## O que fica fora, e por quê

Nada deste pedido fica sem destino. O que não vira código neste plano:

| O quê | Por quê | Onde fica |
| --- | --- | --- |
| Item 17 | Espera a explicação do Jean | Seção "Item 17": entra num PR desta lista ou numa etapa nova aqui |
| Item 12, opção B (sair do MEI) | Depende do contador e do CNPJ, fora do código | Se o Jean escolher B, os Termos v9 e o site entram numa etapa nova aqui |
| O desenho das telas do Reservio (#223) | Já tem Issue e pede o desenho aprovado antes | #223; o tour (PR 12) acompanha o desenho que estiver no ar |
| As "Ideias para depois" da #89 | Não fazem parte deste pedido | #89 |

---

# Depende do Jean (decisões e passos manuais, num bloco só)

**Decisões** (responda na #225 ou no chat; cada uma vira DEC no PR que a aplica):

| # | Decisão | Item | Recomendação |
| --- | --- | --- | --- |
| D1 | O celular com a conversa volta no celular, abaixo dos botões (o teste ao vivo desce cerca de 450 px) | 6 | **Sim**, mais curto e abaixo dos botões; acompanhar os cliques no GA por 2 semanas |
| D2 | O nome "52.970.673 LUAN DUARTE CAVALHEIRO" | 12 | **Opção A agora** (linha própria no rodapé, fora dos dados do Google, com o endereço que a lei pede); **B** depois, com o contador, se quiser tirar o nome civil de tudo |
| D3 | Preço da Implantação completa | 13 | Manter **R$ 999** (já está na tabela `precos` e no site) |
| D4 | A saída antes do fim do plano anual, sem taxa de implantação isentada | 13 | Cobrar só a diferença para o preço do mensal nos meses usados (o que já existe hoje, sem a taxa) |
| D5 | Quando cobrar a Implantação completa | 13 | Na contratação, junto com a primeira cobrança (no teste grátis, no fim do teste, se continuar), porque o trabalho começa logo |
| D6 | Quem já tem a taxa de R$ 999 paga ou em aberto | 13 | Quem pagou ganha o ano de suporte no WhatsApp (passa a ter a Implantação completa); taxa em aberto de quem não quer o serviço é cancelada no Asaas pela Central |
| D7 | Nota fiscal pelo Asaas na produção | 16 | **Sim**, com o código de serviço do contador (se não houver ainda, deixar desligada e ligar num PR depois, anotado aqui) |
| D8 | O onboarding criar sozinho os médicos e os tipos de consulta (Gestão e teste) | 18 | **Sim**; no Essencial, só o texto e a duração padrão |
| D9 | Painel com arquivos à parte (`tour.js`, `app.js`, `sw.js`) em vez de subir o limite de 400 KB | 23, 28 | **Sim**, arquivos à parte carregados só quando precisa, com limite próprio no `verificar_site.mjs` |
| D10 | Guardar o texto dos avisos na Central por 90 dias (substitui a DEC-055) | 26 | **Sim**: o texto já ia para o Telegram (servidor de terceiro); no banco da RXSync, com a Central fechada por senha e código, é mais protegido |
| D11 | Entrada da Central pelo app autenticador (TOTP), com o app Senhas do iPad, mais 10 códigos de recuperação | 26 | **Sim**. Guardar os códigos de recuperação fora do iPad (papel ou outro aparelho) |
| D12 | Notificações no painel só para "Precisam de você" | 28 | **Sim**; outras (nova consulta, documento) depois, se as clínicas pedirem |

**Passos manuais:**

| # | Passo | Quando | Onde |
| --- | --- | --- | --- |
| M1 | Cor do botão do chat no Chatwoot = `#0A5148` | Antes ou depois do PR 1 | Chatwoot › Configurações › Caixas de entrada › a caixa do site › Configurações do widget › Cor |
| M2 | Mandar o endereço que vai no rodapé (se D2 = A) | Antes do PR 1 | No chat |
| M3 | Conta de produção, chave, credencial no n8n e webhook (passos 1 a 4 do item 16) | Antes do PR 10 | Asaas e n8n |
| M4 | Teste da #224 (número de teste num grupo) e conferir se já há conversa de grupo no Chatwoot | Antes e depois do PR 3 | WhatsApp e Chatwoot |
| M5 | Apagar a credencial "Telegram account" e as dos robôs no n8n e os robôs no `@BotFather` | Depois do PR 8 | n8n › Credentials; Telegram |
| M6 | Instalar a Central e o painel no iPad e tocar em "Ativar notificações" | Depois do PR 7 | iPad (passo a passo do item 28) |
| M7 | Ativar a entrada pelo app autenticador e guardar os 10 códigos de recuperação | Depois do PR 7, **antes do Merge do PR 8** | Central › Mais › Segurança |
| M8 | Ligar a chave `termos_v8` (o e-mail de 30 dias sai para quem já é cliente), como a `termos_v7` (J-44) | Depois do PR 9 | Central (nível 3) ou Adminer, como o PR 8 disser |
| M9 | Explicar o item 17 | Quando puder | No chat |

Cada passo manual também entra na #167 (tarefas do Jean) quando o PR que depende dele for aberto.
