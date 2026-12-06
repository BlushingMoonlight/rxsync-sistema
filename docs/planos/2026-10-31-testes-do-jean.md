# RXSync: plano dos testes do Jean (31/10/2026)

<!-- caminhos-antigos: começo (documento histórico: guarda os caminhos da época em que foi escrito; não são conferidos, DEC-208) -->

Versão 2, de 31/10/2026 (a versão 1 tinha decisões em aberto; agora todas estão decididas, abaixo). Issue: #225. Este
arquivo é a fonte única do plano, no mesmo formato do [`docs/front/plano.md`](../front/plano.md): começo (o roteiro e as
regras), meio (os 28 itens, conferidos no código) e fim (os PRs em ordem, o que o Jean confere em cada um e as duas
paradas).

**O plano é fechado: os 28 itens, nos 11 PRs da tabela, e acabou.** Nada vira Issue nova. O que aparecer durante o
trabalho entra no PR da etapa ou na seção "O que fica fora" deste arquivo, com destino e PR. **O último PR (PR 11)
fecha a #225 e a #224.** A #66 (Asaas em produção) continua aberta: o item 16 ficou para depois (decisão do Jean de
01/11/2026, "O que fica fora").

Conferido no código em 31/10/2026: `rxsync` 6d7525e e `rxsync-sistema` 604b5c3. Próximo SQL livre: **080**. Próxima
decisão: **DEC-174**. Os números de SQL e de DEC abaixo são os previstos; se outro PR entrar antes, cada PR usa o próximo
livre e corrige este arquivo.

## Andamento

Os PRs são **empilhados**: cada branch nasce da branch do PR anterior do mesmo repositório, e o Merge segue a ordem da
tabela "Os PRs". Cada PR do `rxsync-sistema` marca aqui o próprio PR e o PR do `rxsync` da mesma etapa.

- [x] **PR 0 · Este plano** (`rxsync-sistema` #226).
- [x] **Etapa 1 · Página inicial** (só site): PR 1 (`rxsync` #103) e PR 2 (`rxsync-sistema`, mapa e decisões). Itens 1 a 12. Feita em 31/10/2026 (DEC-174 e DEC-175).
- [x] **Etapa 2 · Atendimento e IAs** (só servidor): PR 3 (`rxsync-sistema`). Itens 25 e 24 (servidor). Feita em 31/10/2026 (`sql/080`, DEC-176).
- [x] **Etapa 3 · Onboarding, primeiro acesso e o tour (servidor)**: PR 4 (`rxsync-sistema`) e PR 5 (`rxsync`). Itens 18 a 22, 23 (servidor) e 24 (tela do painel). Feita em 31/10/2026: #229 e `rxsync` #104 (`sql/081`, DEC-177 e DEC-178).
- [x] **Etapa 4 · Central de avisos, entrada e app**: PR 6 (`rxsync-sistema`) e PR 7 (`rxsync`). Itens 26, 27, 28 e 24 (tela da Central). Feita em 31/10/2026: #230 e `rxsync` #105 (`sql/082`, DEC-179 a DEC-181).
- [x] **Etapa 5 · Implantação completa, contratação, documentos e o fim do Telegram**: PR 8 (`rxsync-sistema`) e PR 9 (`rxsync`). Itens 13, 14, 15 e 12 (documentos). **Parada 1 antes do Merge do PR 8.** Feita em 01/11/2026 (`sql/083`, DEC-182 a DEC-184).
- [x] **Etapa 6 · Tour guiado**: PR 10 (`rxsync`). Item 23. Feita em 01/11/2026: `rxsync` #107 (o PR 9 é o `rxsync` #106). A lista de caminhos não mudou (`painel_alcance --gravar`).
- [x] **Etapa 7 · Fechamento**: PR 11 (`rxsync-sistema`, #232). Fecha a #225 e a #224. **O item 16 (Asaas em produção) saiu da etapa:** decisão do Jean de 01/11/2026, o Asaas continua no sandbox ("O que fica fora"; DEC-185, adiada). Ficou no PR 11 o que não depende da produção: o 30 não cobra a clínica de teste da cobrança na produção, pronto para o dia da troca.
- [x] ~~**Item 17** (data de vencimento da mensalidade): espera a explicação do Jean; ver "Item 17" abaixo.~~ Riscado pelo Jean no plano de zerar (D-06 = B, 19/11/2026): a Central já muda a data da próxima cobrança e o vencimento.

## Roteiro para o Claude Code (comece aqui)

**Para o Jean, em cada conversa nova:** escreva só *"Siga o roteiro do `docs/planos/2026-10-31-testes-do-jean.md` e
faça o próximo PR."* Antes de mexer num workflow, o Claude pede a cópia nova do n8n (commit em `.github/backup-agora` na
`main`, a exceção do `CLAUDE.md`) e espera o `[backup]` chegar.

**Regras de cada sessão:**

1. **Começo, meio e fim.** O plano é fechado: os 28 itens, nos 11 PRs da tabela. Nada vira Issue nova. O que aparecer
   no meio do trabalho entra no PR da etapa (se couber) ou na seção "O que fica fora", com destino e PR. O último PR
   (PR 11) fecha a #225 e a #224 (a #66 fica aberta: o item 16 foi para "O que fica fora").
2. Leia antes o `CLAUDE.md` dos dois repositórios e este arquivo inteiro. Faça os PRs em ordem; cada um inteiro.
3. **Escopo fechado.** Cada PR tem a lista do que entra, na tabela "Os PRs". Tudo da lista entra; nada fora dela.
4. **Correção é no mesmo PR**, antes do Merge. Se quebrar depois do Merge, reverte-se o PR e refaz-se certo.
5. Quando este arquivo e o código discordarem sobre um **fato**, vale o código: corrija este arquivo no mesmo PR. Sobre
   uma **decisão**, vale este arquivo.
6. Sempre: DEC-153 (nada do antigo cliente Enterprise: a demonstração por link do antigo cliente Enterprise, workflow 42, tabelas `demo_*` e o
   repositório do antigo cliente Enterprise não mudam), a P9 (sem promessa absoluta nem número que não se prove), o Âncora e a P12
   (cores e tamanhos só no `assets/ancora/tokens.css`, branco, Inter, títulos do site em Figtree, pesos até 600, sem
   sombra de cartão, sem degradê), DEC-003 (servidor primeiro, aceitando o jeito novo e o antigo), DEC-122 (`SET LOCAL`
   no começo de todo SQL), DEC-108 (nenhum `require` no n8n; **o Web Crypto não está no n8n do servidor**: o 00 avisou
   "Web Crypto indisponível" em 26/10/2026) e a regra dos caminhos (#219).
7. **Sem Telegram em nada novo.** Nenhum aviso novo vai ao Telegram; o PR 8 tira o Telegram de vez.
8. PR em português, no modelo do repositório, com "Merge depois do #N" no topo, fotos (390 px e 1024 px) quando houver
   tela e "o que o Jean confere" em até 5 linhas. Rode o `verificar.mjs`, o `verificar_site.mjs` e os testes antes de
   abrir.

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
- **PR 1.** Decidido (D1): volta no celular, abaixo dos botões; a DEC-174 registra (muda o que a P7 decidiu).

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
- **Passo do Jean:** M1 (a cor do widget no Chatwoot). **PR 1.**

### 12. "52.970.673 LUAN DUARTE CAVALHEIRO" no site (decidido: D2)
- **Todos os lugares (conferido):**
  - `index.html`: rodapé (linha 1651) e os dados estruturados para o Google (`legalName`, linha 601);
  - os guias: o `guias/_fonte/molde.html` (linha 109) e, montados dele, `guias/index.html` e os 6 guias publicados;
  - `privacidade.html` (seção 1, linha 95);
  - os Termos v1 a v7 (`termos/2026-10-v1.html` a `v7`, a qualificação das partes);
  - fora do site: os e-mails (workflows 20 a 25, 30 e 31 e o `sql/064`) e o `onboarding.html` já mostram só "RXSync
    Tecnologia e Automação em Saúde — CNPJ 52.970.673/0001-78"; as cobranças do Asaas mostram o nome da conta do Asaas.
- **Decisão do Jean (D2, 31/10/2026):** o nome sai de todo lugar visível e dos dados estruturados. No lugar, sempre
  "RXSync Tecnologia e Automação em Saúde — CNPJ 52.970.673/0001-78" (o CNPJ fica). Sem endereço no rodapé.
  - **PR 1:** rodapé e dados do Google do `index.html` (`legalName` sai; fica `name` e `taxID`), o molde dos guias e os
    guias montados de novo (o rodapé vem do molde e muda em todos de uma vez; o `guias_telas.mjs` testa);
  - **PR 9:** `privacidade.html` (Política v20, com data) e os Termos a partir da v8. **Os Termos v1 a v7 não mudam**
    (são o registro do que cada clínica aceitou);
  - **fora:** o nome na conta do Asaas só muda quando o CNPJ mudar (seção "O que fica fora").
- **Risco anotado (Decreto 7.962/2013, art. 2º; conferir no texto oficial):** o site que vende pela internet mostra o
  **nome empresarial** e o CNPJ e o **endereço físico e eletrônico**. Para o MEI, o nome empresarial é o número do CNPJ
  com o nome civil. Sem o nome empresarial e sem o endereço físico, o site fica fora do que o decreto pede; o risco é
  de fiscalização do consumidor (Procon), e o Jean o aceita (DEC-175, que substitui a parte da DEC-004 sobre o nome no
  site). O e-mail de contato e o CNPJ continuam visíveis.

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
| Preços (`precos`, `sql/046`; `rx_precos`, `rx_taxa_implantacao`) e a cópia `rxsync/scripts/precos_oficiais.json` | `implantacao = 999`, obrigatória no mensal | a mesma chave vira o preço do serviço opcional (R$ 999, decidido: D3); nenhum preço escrito fora da tabela |
| Site, `index.html` | `preco-sub` dos dois planos ("implantação de R$ 999…"), a caixa "O que a implantação de R$ 999 inclui", as perguntas "Por que existe a implantação de R$ 999?", "o que acontece no fim do teste" ("e, no mensal, a implantação"), "como cancelo" (o anual "paga a implantação que foi isentada"), "Posso trocar de plano?" ("sem nova implantação"), "Na implantação, você define o que é urgência" (vira "Na configuração…"), o rodapé dos planos e os mesmos textos nos dados estruturados (FAQ) | planos sem taxa; uma caixa "Implantação completa (opcional)" com o que inclui e o preço; as perguntas reescritas; a saída antes do fim do anual cobra só a diferença para o mensal (D4) |
| `contratar.html` | o resumo e o valor (`valor_setup`) | uma caixa **desmarcada** "Quero a Implantação completa (R$ 999, uma vez só)", com o que inclui; o resumo mostra a soma só se marcada |
| Termos (v7: cláusulas 4.3, 4.5, 11.1 e o fim do teste) | taxa obrigatória no mensal, isenta no anual, cobrada 7 dias depois do go-live | **Termos v8**: a taxa sai; entra uma cláusula do serviço opcional (o que inclui, o ano de suporte, quando é cobrado, o direito de desistir); a saída antes do fim do anual cobra só a diferença para o mensal (D4). Para quem já é cliente: aviso de 30 dias, como a `termos_v7` (`sql/063`, J-44) |
| Política de Privacidade | cita "avisos de implantação" | v20 (junto com o item 14 e a saída do Telegram, item 26) |
| Workflow 20 (Cadastro) | `valor_setup = implantacao` no mensal | só se a caixa vier marcada (e aceita o pedido antigo sem a caixa, DEC-003) |
| Workflow 21 e 25 (teste grátis) | e-mails com a linha "Implantação, se continuar" | a linha só aparece para quem contratou o serviço |
| Workflow 30 (Cobrança Asaas) | "taxa avulsa" de implantação 7 dias depois do go-live; e-mail "Taxa de implantação"; aviso "Taxa de implantação recebida" | a cobrança avulsa só para quem contratou; nome "Implantação completa"; cobrada junto com a primeira cobrança e, no teste grátis, no fim do teste, se continuar (D5) |
| Workflow 31 (Gestão de assinantes) | conta "em implantação" no resumo; a nota da taxa no cancelamento | só os textos; o estado `Em implantação` do cadastro continua (é a etapa, não a taxa) |
| Workflow 24 (Painel) | "Não há nova taxa de implantação (cláusula 4.5)" na troca de plano | sai a frase |
| Painel (`11_conta.js`) | "mais a taxa de implantação" em Conta › Plano e pagamento | mostra "Implantação completa: suporte no WhatsApp até dd/mm/aaaa" para quem contratou |
| Central (`04_hoje.js`, `05_clientes.js`, `06_telas.js`, `07_admin.js`) e o workflow 04 (`implantacao_isentar`) | isentar a taxa | a ficha mostra se a clínica contratou o serviço, até quando vai o suporte, e "Cancelar a cobrança da implantação" no lugar de "Isentar" (a ação "Cobrar a Implantação completa" saiu do plano até uma clínica pedir, DEC-187); o Financeiro deixa de contar a taxa como receita prevista de todos |
| Prospecção (`sql/049` e `sql/058`, o prompt dos workflows 51 e 52) | "Implantação: no plano mensal, R$ 999, uma vez só" | "Implantação completa opcional" |
| Workflow 02 (textos dos avisos) | "Taxa de implantação" | "Implantação completa" |
| Decisões | DEC-164 (taxa mantida) | substituída por uma DEC nova (DEC-182) |
| Mapa | `planos.md`, `financeiro.md`, `clientes.md`, `site.md`, `funcionalidades.md`, `jornadas.md` | atualizados no PR 8 |

- **Banco:** `sql/083` acrescenta ao `cadastro` `implantacao_completa` (boolean) e `implantacao_suporte_ate` (date), com
  comentário por coluna, e atualiza as funções da prospecção e da Central.
- **Asaas:** só a cobrança avulsa, que passa a ser opcional; nada muda na assinatura.
- **Quem já pagou ou tem a taxa em aberto (D6):** quem pagou ganha o ano de suporte (`implantacao_completa` e `implantacao_suporte_ate` preenchidos pelo `sql/083`); a taxa em aberto de quem não quer o serviço é cancelada pela Central (ação nova "Cancelar a cobrança da implantação", pedido ao Asaas pelo 31).
- **PR 8 e PR 9.** Decidido (D3 a D6, DEC-182).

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
**Adiado (decisão do Jean, 01/11/2026; DEC-185):** o Asaas continua no sandbox até o Jean decidir. Os passos abaixo
valem para o dia da troca; o PR da troca é só o SQL de ligar a produção.

O código está pronto desde o `sql/062` (#66): o endereço vem da chave `asaas_ambiente` da Central (`rx_asaas_api()`, lida
pelos workflows 24, 25, 30 e 31). O que falta é do Jean, nesta ordem (com o PR da troca no fim):

1. **Conta de produção aprovada** no Asaas (`www.asaas.com`, com os documentos do CNPJ). Em *Minha conta › Integrações*,
   gere a **chave da API de produção** (começa com `$aact_prod_`). Guarde só no n8n: nunca em PR, Issue ou chat.
2. **n8n › Credentials › "Asaas Sandbox"**: cole a chave de produção no lugar da atual e salve (pode renomear para
   "Asaas"). Os 24 nós dos workflows 24, 25, 30 e 31 usam essa credencial; nenhum muda.
3. **Asaas (produção) › Integrações › Webhooks › Adicionar**: endereço
   `https://rxsync-n8n-e38038-187-127-49-110.sslip.io/webhook/asaas`, versão da API v3, eventos de **cobrança**
   (`PAYMENT_*`), e no "Token de autenticação" o **mesmo valor** da credencial "Asaas webhook" do n8n (n8n ›
   Credentials › "Asaas webhook", campo do valor). Ative a fila.
4. **Nota fiscal** (decidido, D7): quando o contador passar o código de serviço, cadastre no Asaas a inscrição
   municipal e o código; ligar é um PR (`NFSE.ativo` nos nós "Quem cobrar" e "Entender evento" do 30, com o código).
   Até lá, fica desligada.
5. Avise no chat: o **PR da troca** é um SQL novo (o próximo número livre) que, num arquivo só:
   - troca `asaas_ambiente` para `producao`;
   - limpa as colunas `asaas_*` das clínicas de teste e da clínica de teste da cobrança (`cobranca_teste_cliente`), que
     não existem na produção;
   - deixa a clínica de teste da cobrança como interna e a `cobranca_teste_cliente` vazia;
   - avisa em Financeiro se sobrar clínica de verdade com número do sandbox;
   - **as clínicas que pagam por Pix fora do Asaas (DEC-188; hoje, a da CLI-904):** recriar a assinatura na
     produção com o **próximo vencimento certo**, sem cobrar o que já foi pago. Para cada uma: apaga os números do sandbox
     (`asaas_cliente_id`, `asaas_assinatura_id`, `asaas_taxa_id`, `asaas_link`, `asaas_cobranca_em`, `asaas_valor`); põe
     em `cobranca_inicio` o próximo dia 18 que ainda não foi pago (a última mensalidade paga é o "Recebi em dinheiro" do
     sandbox ou um combinado `pagamento_fora_asaas`; ex.: troca em 05/12/2026 com novembro pago → 18/12/2026); mantém
     `implantacao_paga_em` (a Implantação completa nunca é cobrada de novo) e tira o `asaas_sem_avisos` (na produção, ela
     recebe os avisos do Asaas). Na rodada seguinte, o 30 cria o cliente e a assinatura na produção com essa data. Antes
     de publicar, o Jean confere com a clínica o que já foi pago.
   O 30 já não cobra a clínica de teste da cobrança na produção (PR 11). Depois do "Publicar" verde, some a etiqueta
   "Asaas no sandbox" da Central.
6. **Teste real:** contrate um plano com o seu próprio cartão ou Pix, veja a cobrança chegar, pague, veja "Pagamento
   confirmado" (item 15) e o e-mail; depois cancele e peça a devolução pelo Asaas.

- **Fica fora deste plano** (decisão do Jean, 01/11/2026). No PR 11 ficou só a regra do 30 que não cobra a clínica de teste na produção. **Passo do Jean, no dia da troca:** M3 (passos 1 a 4), depois o PR da troca.

### 17. ~~"Data de vencimento da mensalidade" de uma cliente~~ (riscado: D-06 = B do plano de zerar)
- **[O JEAN EXPLICA DEPOIS].** O que existe hoje: a Central muda a data da próxima cobrança e o vencimento
  (`cobranca_proxima_data` e `cobranca_vencimento`, workflow 04 e pedidos ao Asaas pelo 31, DEC-064).
- **Quando o Jean explicar:** o Claude confere no código e acrescenta aqui o onde, a causa e a correção. Se for do
  financeiro, entra no PR 8 (ou no PR da troca do Asaas, se for só da produção); se não couber em nenhum, vira uma etapa nova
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
- **PR 4 e PR 5.** Decidido (D8): cria os médicos e os tipos no Gestão e no teste; no Essencial, só o texto e a duração padrão.

### 19. "O que ela diz fora do horário" confunde
- **Onde:** passo 3, `mensagem_fora_horario` (linha 255). No servidor, o workflow 10 só usa esse texto quando o paciente
  **pede uma pessoa** fora do "horário da equipe" (`horario_humano`); fora disso, a assistente atende normalmente. O
  painel já chama certo: "Fora do horário da equipe", com a ajuda "O que ela diz quando o paciente pede uma pessoa fora
  desse horário".
- **Correção (recomendada: reescrever, não tirar, porque a assistente usa o texto):** sai do passo 3 e vai para o passo 6,
  logo depois de "Quando ela deve chamar uma pessoa", com o nome do painel ("Quando pedem uma pessoa fora do horário da
  equipe"), a ajuda "A assistente atende e marca consultas a qualquer hora. Isto é só para quando o paciente pedir para
  falar com alguém da equipe e não houver ninguém." e um texto já preenchido que a clínica pode mudar. O workflow 13 (a
  descrição da ferramenta que muda esse campo) já cita o campo pelo nome técnico e não precisa mudar (conferido no PR 4).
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
- **Repositório:** `rxsync` (`onboarding.html`) e `rxsync-sistema` (workflow 22, "Preparar o painel"; `sql/081`,
  `rx_onboarding_preparar`; o texto vai no e-mail do link de conexão, que o 22 já manda).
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
  - **onde guarda:** por pessoa, no servidor, para valer em todos os aparelhos (`painel_usuarios.tour`, jsonb, `sql/081`, no PR 4,
    lido e gravado pela ação do workflow 29), com cópia no aparelho para abrir rápido;
  - **peso:** o tour fica num arquivo à parte (`painel/tour.js`, montado de `painel/fonte/tour/`), carregado só quando há
    tour para mostrar; o `index.html` do painel não cresce. A CSP do painel já aceita script do próprio site (`'self'`).
    O `verificar_site.mjs` passa a limitar também o arquivo à parte (decidido, D9);
  - com "reduzir movimento", sem animação; foco do teclado no cartão; "Esc" = "Ver depois".
  - **Textos:** escritos pelo Claude no PR 10 e conferidos pelo revisor (decisão do Jean, 31/10/2026). O tour da
    Agenda › Horários usa o desenho de hoje; a #223 atualiza o tour junto.
- **Repositório:** `rxsync` (painel, testes `painel_tour.mjs` no Chrome e no Safari, `painel_alcance.mjs`) e
  `rxsync-sistema` (`sql/081`, no PR 4; mapa `painel-novo.md`, catálogo).
- **PR 4** (servidor) **e PR 10** (`rxsync`). Decidido (D9).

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
- **PR 3** (a #224 fecha no PR 11, o último). **Passo do Jean depois (M4):** o teste da #224 (o número de teste num grupo: a mensagem do grupo não recebe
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
- **A central de avisos (decidido: D10, texto por 90 dias):**
  - o 02 grava o **texto** do aviso na Central (`central_avisos.texto`), com os mesmos cuidados de hoje: o que não ia ao
    Telegram continua não indo (nada de dado de paciente; e-mail recebido só com o domínio, DEC-154; a falha sem a
    mensagem de erro, DEC-056). Guardado por **90 dias** (o workflow 03 já apaga `central_avisos` em 90 dias) e apagado
    antes se o Jean apagar. Substitui a DEC-055;
  - **tela Avisos** (a que já existe em Análise, mesmo design da Central): o mais novo no alto, agrupado por dia;
    filtros por assunto (os 7 de hoje, mais Entradas da Central e AVX); "não lidos" em destaque e o número no menu;
    tocar abre o aviso inteiro, com o botão para a clínica citada; "Marcar todos como lidos", "Apagar" (um) e "Apagar
    os lidos" (confirmação de nível 2). "Últimos avisos" em Hoje continua, com os não lidos;
  - **reserva por e-mail, só dos urgentes:** os avisos de **Alertas** (02) e as **falhas** (01) também saem por e-mail
    (Resend) para o e-mail do Jean guardado no banco (`central_acesso.usuario`): assunto "Alerta na Central" e só o
    tipo, a clínica (código CLI-…) e o link para Avisos, **sem o texto** e sem dado de paciente. O mesmo e-mail sai
    quando gravar na Central falhar;
  - **notificação no aparelho** (item 27) para cada aviso, nos assuntos que o Jean escolher;
  - **AVX:** os avisos do formulário da AVX (workflow 41, DEC-128) entram na Central com o assunto "AVX" até a #180;
  - todos os textos dos workflows e da Central que dizem "Telegram" mudam (inclusive "esperando o Telegram" da
    prospecção, a fila do 54, e o R-11 da #220, no 12).
- **Mudou na parada 1 (01/11/2026, DEC-186):** o Jean não quis o app autenticador nem o Telegram. A entrada da Central
  passa a ser e-mail + senha + **código de 6 dígitos mandado só ao e-mail de cadastro da Central** (workflow 04, "Mandar
  código por e-mail"); o app autenticador sai no `sql/083` (PR 8). O texto abaixo (D11) fica como registro do que era.
- **A nova forma de entrar na Central (decidido: D11; substituída pela DEC-186):** código do **app autenticador (TOTP)**, conferido no próprio
  banco (`pgcrypto`: `hmac(…, 'sha1')`, o padrão de 30 segundos e 6 dígitos, aceitando um passo antes e um depois); o
  segredo é sorteado no banco (`gen_random_bytes`) e guardado cifrado (`pgp_sym_encrypt`, com a chave da
  `config_segredos`). O app é o **Senhas** do iPad (iPadOS 17 ou mais novo guarda códigos de verificação) ou outro
  autenticador. Entra-se com e-mail + senha + o código do app; "Lembrar este aparelho" (DEC-109) continua. Na ativação,
  **10 códigos de recuperação** de uso único (o banco guarda só o bcrypt). "Esqueci a senha" pede o código do app (ou um
  de recuperação).
  - **transição sem ficar trancado do lado de fora:** o PR 6 acrescenta o TOTP sem tirar o Telegram; o Jean entra como
    hoje, ativa em Mais › Segurança (lê o QR com o app, digita um código para confirmar, guarda os códigos de
    recuperação) e, a partir daí, o banco **nunca mais** manda código pelo Telegram;
  - **descartadas:** código por e-mail (um e-mail invadido abriria a Central) e a volta do Face ID (saiu pela DEC-109);
  - substitui a DEC-062 e a parte de Telegram da DEC-059 (os avisos de entrada vão para a Central, assunto "Entradas").
- **O fim do Telegram (PR 8), só depois das condições da parada 1:** (a) uma notificação de teste chegou no iPad
  do Jean (M6); (b) o e-mail dos urgentes chegou (o botão "Mandar alerta de teste", hoje em Mais › Segurança, DEC-187), que vai para o mesmo
  e-mail de cadastro que vai receber o código de entrada (DEC-186). A condição (c), o app autenticador (M7), saiu. O PR 8 tira os nós do Telegram dos workflows 01, 02 e 04 e o código de entrada pelo
  Telegram do banco. Depois do Merge do PR 8, o Jean apaga as credenciais e os robôs (M5). A Política v20 e os Termos v8
  (PR 9) tiram o Telegram da lista de quem trata dados.
- **Repositório:** `rxsync-sistema` (`sql/082`; workflows 01, 02, 03, 04, 12, 41, 53, 54 e os textos dos demais; mapa
  `central.md`, `sistema.md`, `central-design.md`; DEC-179 e DEC-180) e `rxsync` (Central: Avisos, Mais › Segurança,
  entrada; testes).
- **PR 6, PR 7 e PR 8.**

### 27. Notificações no app instalado da Central
- **O que funciona no iPad (iPadOS 16.4 ou mais novo, Safari):** notificação de site (Web Push) **só no app instalado**
  na Tela de Início, aberto pelo ícone; o pedido de permissão só sai de um toque ("Ativar notificações"); aparece na
  tela bloqueada e na Central de Notificações, com som, e o número no ícone (`setAppBadge`) funciona. O Safari aceita
  notificação **sem conteúdo** (a mensagem vazia, só com a assinatura VAPID), desde que o app mostre uma notificação a
  cada sinal (se o app não mostrar, o Safari corta a inscrição). Não funciona: no Safari comum, em aba privada e depois
  de tirar o app da Tela de Início (aí é preciso ativar de novo). O Foco do iPad pode silenciar.
- **Como fica, sem infraestrutura nova e sem serviço novo (o Web Crypto não está no n8n do servidor):**
  1. **notificação sem conteúdo:** o servidor manda só o sinal (corpo vazio), então **não há nada para cifrar**. O
     service worker (`central/sw.js`), ao receber, pergunta à Central o que há de novo (ação `push_resumo` do 04, com
     uma chave da inscrição guardada no aparelho; responde só os números por assunto, sem texto) e mostra "Clientes: 1
     aviso novo". Se a pergunta falhar, mostra "Há avisos novos na Central". Tocar abre Avisos;
  2. **assinatura VAPID (ES256) em JavaScript puro**, no nó Code do 02: curva P-256 e SHA-256 escritos no próprio
     código (BigInt), com o `k` determinístico da RFC 6979 (HMAC-SHA-256, também no código), sem `require` e sem Web
     Crypto. Um teste (`scripts/vapid_teste.mjs`, fora do n8n) tira o código do nó, assina e confere a assinatura com o
     `crypto` do Node e com os vetores de teste da curva;
  3. **as chaves VAPID:** a privada é sorteada uma vez pelo banco (`gen_random_bytes`, `sql/082`) e fica só na
     `config_segredos`; a pública é calculada uma vez pelo mesmo código do 02 (rotina de hora em hora "Preparar
     notificações") e guardada na `central_config`, de onde a Central lê para inscrever o aparelho;
  4. as inscrições ficam em `central_push` (o endereço do serviço da Apple, a chave da inscrição só em SHA-256),
     apagadas em "Sair", em "Sair de todos" e quando a Apple responder 404 ou 410;
  5. **reserva:** os urgentes também por e-mail (item 26).
- **Se algo não for possível** (por exemplo, a Apple recusar a mensagem vazia em alguma versão), a alternativa já está
  no plano e não usa Telegram: o e-mail dos urgentes continua, e a Central mostra o número de não lidos no ícone quando
  aberta. Anotar o resultado do teste da parada 1 aqui.
- **Repositório:** `rxsync-sistema` (`sql/082`, workflows 01, 02 e 04; DEC-181) e `rxsync` (Central: `sw.js`, Mais ›
  Segurança › Notificações, CSP com `worker-src 'self'` em `scripts/csp.mjs`).
- **PR 6 e PR 7.** **Passo do Jean (M6):** instalar a Central no iPad e tocar em "Ativar notificações".

### 28. Central e painel sugerem instalar o app e ativar as notificações
- **Onde:** os dois já têm manifest ("Adicionar à Tela de Início"), mas nenhum avisa.
- **Correção:**
  - **um cartão discreto** (não uma janela), no alto de Hoje, só no navegador (não aparece no app já instalado,
    conferido por `display-mode: standalone` e `navigator.standalone`), com "Como instalar" e "Agora não" (some por 30
    dias);
  - **no iPad e no iPhone (não há aviso automático), o passo a passo:**
    1. abra o painel (ou a Central) no **Safari**;
    2. toque no botão **Compartilhar** (o quadrado com a seta para cima, no alto da tela);
    3. role e toque em **"Adicionar à Tela de Início"**;
    4. toque em **"Adicionar"**;
    5. feche o Safari e abra pelo **ícone novo** da Tela de Início;
    6. dentro do app, toque em **"Ativar notificações"** e depois em **"Permitir"**.

    No Chrome do Android e do computador, "Instalar" chama o aviso do próprio navegador.
  - **notificações no painel (decidido: D12):** só para "Precisam de você" (paciente pediu uma pessoa ou teve urgência),
    por pessoa, ligadas pelo cartão de Hoje no app instalado ("Ativar notificações"; conferido no PR 7: o cartão aparece só
    até ligar, e desligar é em Ajustes do aparelho › Notificações › RXSync, sem uma linha a mais em Conta). O workflow 10, quando cria o chamado, chama
    o 02 (`/notificar`, assunto `painel_chamado`, só o código da clínica), que manda o sinal vazio às inscrições daquela
    clínica (`painel_push`); o service worker do painel pergunta ao 29 (`push_resumo`) e mostra "Um paciente precisa de
    você" (sem dado de paciente).
  - **peso do painel (decidido: D9):** instalar e notificações vão num arquivo à parte (`painel/app.js`) e no
    `painel/sw.js`; o `index.html` do painel não cresce.
- **Repositório:** `rxsync` (painel e Central) e `rxsync-sistema` (`sql/082`: `painel_push`; workflows 02, 10 e 29;
  mapa `painel-novo.md`).
- **PR 6 e PR 7.**

---

# Os PRs, em ordem

Merge sempre na ordem da tabela. Os PRs são empilhados (cada branch nasce da anterior do mesmo repositório). Quando a
etapa tem PR nos dois repositórios, o do servidor (`rxsync-sistema`) entra primeiro e aceita o jeito novo e o antigo
(DEC-003); o do site só depois do "Publicar" verde (Actions) e do n8n importado.

| PR | Repositório | Itens | O que entra | Workflows e SQL | O que o Jean confere (até 5 linhas) |
| --- | --- | --- | --- | --- | --- |
| **0** | `rxsync-sistema` | todos | Este plano e a #225 no índice da #89 | — | — |
| **1** | `rxsync` | 1 a 12 | Página inicial no celular: rótulo, botões, menu, topo, sem barra, celular com a conversa, efeitos do topo, "Para você", lista dos planos, calculadora, botão do chat; o nome sai do rodapé, dos dados do Google e dos guias | — | No iPhone e no iPad: topo, botões de duas linhas, a conversa, o chat (abrir, fechar, mesmo botão), o rodapé; com "reduzir movimento", nada anima |
| **2** | `rxsync-sistema` | 1 a 12 | Mapa (`site.md`, `funcionalidades.md`), DEC-174 (página inicial) e DEC-175 (o nome no site) | — | Merge depois do PR 1 |
| **3** | `rxsync-sistema` | 25, 24 (servidor) | Grupos e status ignorados na conexão e no atendimento (#224); limpeza de formato e os lugares do painel e da Central nos assistentes 13 e 06; simulador | 06, 10, 13, 23, 52, 54; `sql/080` | Teste do grupo (M4); no chat do painel, uma pergunta com lista: sem asteriscos |
| **4** | `rxsync-sistema` | 18, 19, 21, 22, 23 (servidor) | Listas do onboarding (texto para a assistente, médicos e tipos), o "fora do horário da equipe", o painel criado no fim do onboarding com o e-mail "Crie a senha", o teste antes de conectar sem erro, onde o tour fica guardado | 22, 23, 29; `sql/081` | Actions verde |
| **5** | `rxsync` | 18 a 22, 24 (painel) | `onboarding.html` (listas, tela final com dois caminhos), `conectar.html` no Âncora, painel (estado e Hoje antes de conectar, chat sem asteriscos) | — | Contratação de teste: listas, ir ao painel sem conectar, criar a senha (o e-mail chega), testar a assistente, Hoje sem "Voltar" quebrado, o /conectar |
| **6** | `rxsync-sistema` | 26, 27, 28 (servidor) | Avisos com texto na Central, e-mail dos urgentes, entrada pelo app autenticador (o Telegram fica até a ativação), notificações sem conteúdo (VAPID em JavaScript puro), "Precisam de você" no painel | 01, 02, 03, 04, 10, 12, 29, 41, 53, 54; `sql/082` | Actions verde |
| **7** | `rxsync` | 26, 27, 28, 24 (Central) | Central: Avisos nova, Mais › Segurança (app autenticador, códigos de recuperação, notificações), cartão "Como instalar"; painel: instalar e notificações (arquivos à parte), `sw.js`, CSP | — | Parada 1 (abaixo) |
| **8** | `rxsync-sistema` | 13, 14, 15, fim do Telegram | Implantação completa opcional, consentimento de e-mails, "Pagamento confirmado" com a chave de uso único, Termos v8 (chave `termos_v8` e o e-mail de 30 dias), **sai o Telegram dos 01, 02 e 04** | 01, 02, 04, 20, 21, 24, 25, 30, 31; prospecção pelo SQL; `sql/083` | **Só depois da parada 1** (M6, e-mail dos urgentes, M7). Actions verde |
| **9** | `rxsync` | 13, 14, 15, 12 (documentos) | `index.html` (planos e Dúvidas), `contratar.html` (duas caixas, "Pagamento confirmado"), Termos v8, Política v20 (sem o nome, sem o Telegram, novidades), painel (Plano e pagamento, Termos v8), Central (ficha; os textos que ainda dizem "Telegram": entrada, Ajustes, Segurança, Avisos de antes), `precos_oficiais.json` | — | Contratar no sandbox com e sem a Implantação completa e os e-mails; pagar e ver "Pagamento confirmado"; depois, M8 e M5 |
| **10** | `rxsync` | 23 | Tour (arquivo à parte, textos escritos pelo Claude e conferidos pelo revisor), "Rever o tour" em Conta | — | Abrir cada tela pela primeira vez, "Ver depois", "Pular" e "Rever o tour" |
| **11** | `rxsync-sistema` | — (16 ficou fora) | O 30 não cobra a clínica de teste da cobrança na produção (pronto para o dia da troca); DEC-185 adiada; fecha a #225 e a #224 | 30 ("Ler cadastros") | Actions verde |

Em todo PR do `rxsync` que muda uma página do site ou do painel, o mapa vai no PR do `rxsync-sistema` da mesma etapa (no
PR 2, para a etapa 1; o do PR 10, no PR 4). Mudou um caminho do painel ou da Central: a lista de caminhos é gravada no
`rxsync` e copiada para cá no PR da mesma etapa.

## As duas paradas

**Parada 1, antes do Merge do PR 8 (o que tira o Telegram).** Com os PRs 1 a 7 no ar (sem app autenticador, DEC-186):
1. Central no iPad: Safari › a Central › Compartilhar › "Adicionar à Tela de Início" › "Adicionar"; abra pelo ícone.
2. Entre como hoje (o código ainda chega no Telegram, até o PR 8). Não ative o app autenticador: ele sai no PR 8.
3. Mais › Segurança › "Ativar notificações" › "Permitir". Toque em "Mandar alerta de teste" (no mesmo cartão das notificações desde a auditoria de 01/11/2026): a notificação
   chega no iPad (M6) e o e-mail "Alerta na Central" chega na caixa do e-mail de cadastro da Central (o mesmo que vai
   receber o código de entrada).
4. Se os 2 chegaram, Merge do PR 8 e espere o "Publicar" verde. Depois, "Sair" e entre de novo: o código chega no e-mail.
   Se a Central não tiver um e-mail de cadastro válido, o "Publicar" do PR 8 fica vermelho com "A Central precisa de um
   e-mail de cadastro válido antes deste PR" e nada do PR 8 vai ao ar (nem os workflows).

**Parada 2: saiu.** O Asaas continua no sandbox (decisão do Jean, 01/11/2026). Os passos 1 a 4 do item 16 (M3) ficam para o dia da troca, antes do PR que liga a produção.

## O que fica fora, e por quê

| O quê | Por quê | Destino |
| --- | --- | --- |
| ~~Item 17~~ | ~~Espera a explicação do Jean~~ Riscado (D-06 = B do plano de zerar): a Central já resolve | Seção "Item 17": entra num PR desta lista (o 8 ou o 11) ou numa etapa nova aqui, nunca numa Issue |
| Item 16: o Asaas em produção | Decisão do Jean (01/11/2026): Asaas no sandbox até ele decidir | Os passos estão no item 16; o PR da troca é só o SQL de ligar a produção (DEC-185, adiada). A #66 continua aberta |
| O nome civil na conta do Asaas (cobranças e boletos) | O Asaas mostra a razão social do CNPJ; só muda quando o CNPJ mudar (sair do MEI) | Quando o Jean mudar o CNPJ: Termos v9, Política e conta do Asaas, numa etapa nova aqui |
| O desenho das telas do Reservio (#223) | Já tem Issue e pede o desenho aprovado antes | #223; o tour (PR 10) acompanha o desenho que estiver no ar e a #223 atualiza o tour junto |
| Nota fiscal ligada | Falta o código de serviço do contador (D7) | Ligar é o passo 4 do item 16 (`NFSE.ativo`), num PR, depois da troca |
| As "Ideias para depois" da #89 | Não fazem parte deste pedido | #89 |

---

# Decisões do Jean (31/10/2026, todas decididas)

| # | Decisão | Item | Vira |
| --- | --- | --- | --- |
| D1 | O celular com a conversa volta no celular, abaixo dos botões | 6 | DEC-174 |
| D2 | O nome "52.970.673 LUAN DUARTE CAVALHEIRO" sai de tudo o que é visível e dos dados estruturados; fica "RXSync Tecnologia e Automação em Saúde — CNPJ 52.970.673/0001-78"; sem endereço; Termos v1 a v7 não mudam | 12 | DEC-175 (substitui a parte da DEC-004), com o risco do Decreto 7.962/2013 |
| D3 | Implantação completa por R$ 999 | 13 | DEC-182 |
| D4 | Saída antes do fim do anual cobra só a diferença para o mensal | 13 | DEC-182 |
| D5 | Cobrar junto com a primeira cobrança; no teste grátis, no fim do teste, se continuar | 13 | DEC-182 |
| D6 | Quem já pagou ganha o ano de suporte; taxa em aberto de quem não quer o serviço é cancelada pela Central | 13 | DEC-182 |
| D7 | Nota fiscal pelo Asaas sim, quando o contador passar o código de serviço; até lá desligada; ligar é um PR depois da troca | 16 | DEC-185 (adiada) |
| D8 | O onboarding cria os médicos e os tipos no Gestão e no teste | 18 | DEC-177 |
| D9 | Arquivos à parte no painel (`tour.js`, `app.js`, `sw.js`) | 23, 28 | DEC-178 |
| D10 | Texto dos avisos na Central por 90 dias (substitui a DEC-055) | 26 | DEC-179 |
| D11 | Entrada da Central pelo app autenticador (app Senhas do iPad) e 10 códigos de recuperação (substitui a DEC-062). **Mudou na parada 1:** código só no e-mail de cadastro, sem app e sem Telegram | 26 | DEC-180, DEC-186 |
| D12 | Notificações no painel só para "Precisam de você" | 28 | DEC-181 |

DEC-176 é a dos grupos (item 25), DEC-183 a do consentimento de e-mails (item 14) e DEC-184 a do fim do Telegram (item 26).

# Passos manuais do Jean

| # | Passo | Quando | Onde |
| --- | --- | --- | --- |
| M1 | Cor do botão do chat no Chatwoot = `#0A5148` | Depois do PR 1 | Chatwoot › Configurações › Caixas de entrada › a caixa do site › Widget › Cor |
| M3 | Conta de produção, chave, credencial no n8n e webhook (passos 1 a 4 do item 16) | Quando o Jean decidir a troca (adiado), antes do PR que liga a produção | Asaas e n8n |
| M4 | Número de teste num grupo (#224) | Depois do PR 3 | WhatsApp e Chatwoot |
| M5 | Apagar a credencial "Telegram account" e as dos robôs no n8n e os robôs no `@BotFather` | **Só depois do Merge do PR 8**, que só acontece depois de M6, do e-mail dos urgentes e de M7 | n8n › Credentials; Telegram |
| M6 | Instalar a Central (e o painel) no iPad e ativar as notificações; uma notificação de teste chega | Parada 1 | iPad |
| M7 | ~~Ativar a entrada pelo app autenticador~~ (saiu: o código vai ao e-mail de cadastro, DEC-186) | — | — |
| M8 | Ligar a chave `termos_v8` (o e-mail de 30 dias sai para quem já é cliente), como a `termos_v7` | Depois do PR 9 | Central, como o PR 8 disser |
| M9 | ~~Explicar o item 17~~ (saiu: o item 17 foi riscado, D-06 = B do plano de zerar) | — | — |

(O M2 saiu: sem endereço no rodapé, D2.)
