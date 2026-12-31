# Telas no celular Android (27/10/2026)

**Pedido do Jean:** no Samsung Galaxy S26, a página inicial já abria "estranha" (print em
[`docs/front/fotos/celular-s26-print-do-jean.webp`](../front/fotos/celular-s26-print-do-jean.webp), no Chrome do Android).
O pedido: achar a causa, conferir todas as páginas do site no Android, no iPhone, no iPad e no computador, e corrigir só
o que está quebrado, sem redesenhar.

**Base:**
- `rxsync` c68adf9;
- `rxsync-sistema` 88a6c1a.

**Ficaram de fora** (não mudam): a demonstração por link do antigo cliente Enterprise (DEC-153) e o app do paciente da demonstração (`demo/clinica/app/`).

## A causa do que o Jean viu

O S26 mostra as páginas com **360 px** de largura. No topo da página inicial, o botão "Testar 7 dias grátis, sem cartão"
não podia quebrar linha (`white-space: nowrap`) e, no tamanho grande, mediu **347 px**, mas no celular só cabem 328 px
(360 menos as margens).

O botão alargou a coluna inteira. O selo, o título e o próprio botão passaram da borda e foram cortados, porque a página
esconde o que passa para o lado em vez de rolar. Em 384 px ou mais, e nos 390 px do iPhone onde as telas eram testadas,
esse topo cabe; por isso nunca apareceu.

Duas coisas do Android pioram o resto:

1. **A letra maior.** O Chrome do Android de hoje aplica o tamanho de letra do sistema como zoom da página: com 130% num
   celular de 360 px, a página passa a ter **277 px** de largura. Foi assim que medi a "letra maior".
2. **O escurecimento automático** (o "escurecer sites" do Chrome e o modo escuro do Samsung Internet). O `tokens.css`
   dizia `color-scheme: light`, mas isso **não impede** o Android de escurecer a página sozinho. Medi com o Chromium
   completo e o escurecimento ligado: todas as páginas escureciam. Só `color-scheme: only light` impede. O Âncora diz
   que o escuro vem só da escolha da pessoa.

## Como conferi

- **Playwright no Android:** Chromium com cara de Android (toque e densidade 3), em 360, 384 e 412 px, e em 277 px para a
  letra de 130%.
- **Playwright no iPhone e no iPad:** WebKit em 360, 390, 820 e 1280 px.
- **O que medi em cada tamanho:** rolagem para o lado; o que passa da borda e fica cortado; elementos fixos; campos com
  letra menor que 16 px; e o `100vh`.
- **Página rolada:** medi também no meio e no fim de cada página, porque a barra do topo muda ao rolar.
- **Painel e Central:** entrei com os dados de teste dos próprios scripts (`painel_p1.mjs` e `central_telas.mjs`) e
  passei por todas as telas, em 277, 360, 384 e 412 px. O painel também no WebKit.

## Página × largura

"ok" = aparece certo. Onde houve problema, a célula diz qual, e todos foram corrigidos neste lote. O "escuro" é o
escurecimento automático do Android, que valia para todas as páginas antes da correção.

| Página | 360 | 384 | 412 | 390 (iPhone) | 820 (iPad) | 1280 | Letra 130% (277) | Escuro forçado |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Página inicial | **topo cortado** (o print) | ok | ok | ok | ok | ok | **planos, "Em resumo" e menu do topo cortados** | **escurecia** |
| Contratar | ok | ok | ok | ok | ok | ok | ok | **escurecia** |
| Onboarding | ok | ok | ok | ok | ok | ok | ok | **escurecia** |
| Conectar | ok | ok | ok | ok | ok | ok | ok | **escurecia** |
| Teste (ambiente de teste) | ok | ok | ok | ok | ok | ok | ok | **escurecia** |
| Política | ok (tabela rola dentro dela) | ok | ok | ok | ok | ok | ok | **escurecia** |
| Termos v1 a v7 | **página rola para o lado** (tabelas) | **rola** | **rola** | **rola** | ok | ok | **rola** (tabelas e um endereço longo) | **escurecia** |
| Exclusão da conta | ok | ok | ok | ok | ok | ok | ok | **escurecia** |
| `autoedicao.html` (só leva ao painel) | ok | ok | ok | ok | ok | ok | ok | **escurecia** |
| 404 | **cartão 9 px fora de cada lado** | **idem** | **idem** | **idem** | ok | ok | **idem** | **escurecia** |
| Painel (todas as telas) | ok | ok | ok | ok | ok | ok | ok | **escurecia** |
| Central (todas as telas) | **Crescimento (90 dias) rola para o lado** | ok | ok | ok | ok | ok | **Crescimento rola; etiqueta da Prospecção empurra a tela** | **escurecia** |
| Demonstração (entrada, central, escopo, manual) | ok | ok | ok | ok | ok | ok | ok | **escurecia** |

Também conferido, sem problema:
- **Campos que dão zoom ao tocar no iPhone** (letra menor que 16 px): só os dois campos-isca contra robôs da página
  inicial, que ficam escondidos fora da tela.
- **`100vh`:** só em altura mínima (não corta nada) e na barra lateral da Central de iPad para cima.
- **Elementos fixos** (aviso de cookies, botão do chat, barra de baixo): nenhum cobre botão de forma permanente. No print,
  o botão do chat cobria a ponta do botão grande só porque o botão grande estava largo demais.
- **Textos espremidos na Central com a letra de 130%:** colunas de 95 a 119 px que quebram linha, mas se leem. Não contam.

## O que foi corrigido (`rxsync`)

Só CSS, mais um meta. Nenhum texto, preço ou ordem de seção mudou, e o visual do Âncora fica igual. Fotos de antes e
depois em 360 px em `docs/front/fotos/` (este PR); as da letra de 130% são 277 px, o mesmo que 130% num celular de 360.

| # | O quê | Onde | Fotos |
| --- | --- | --- | --- |
| 1 | No celular, os botões da página inicial quebram linha; até 374 px, o botão grande tem menos espaço interno (o "Testar 7 dias grátis, sem cartão" cabe numa linha) | `index.html` (estilo da página) | `celular-360-topo-antes/depois.png` |
| 2 | Letra maior: a etiqueta "até 2 meses grátis" desce para baixo de "Anual"; a faixa "Em resumo" vira uma coluna abaixo de 340 px; o "Começar grátis" da barra do topo some abaixo de 360 px (como já devia, mas uma regra posterior o trazia de volta e empurrava o menu para fora) | `index.html` | `celular-360-letra130-planos-*`, `celular-360-letra130-resumo-*` e `celular-360-letra130-topo-rolado-*` |
| 3 | Termos v1 a v7: a tabela rola dentro dela e o endereço longo quebra linha. Só nas folhas de estilo: o texto dos Termos não muda (o `documentos_csp.mjs` confere letra por letra) | `assets/css/termos-2026-10-v1/v2/v3.css` | `celular-360-termos-*` |
| 4 | 404: o cartão cabe (`box-sizing`) | `404.html` | `celular-360-404-*` |
| 5 | Claro sempre: `color-scheme: only light` | `assets/ancora/tokens.css` (vale para o painel e a Central, montados de novo), `demo/clinica/comum/ancora.css`, as folhas dos Termos e um meta na página inicial, na exclusão da conta, no teste e no `autoedicao.html` (que não carregam o `tokens.css`) | `celular-360-escuro-forcado-*` |
| 6 | Central › Crescimento (90 dias): as 90 barras cabem em 360 px (e em 277 px); com a letra maior, a etiqueta longa quebra linha | `central/fonte/estilo.css` | `central-360-crescimento-*` |

**Teste novo:** `scripts/site_celular.mjs` (roda junto no `testes_tela.mjs`). As 19 páginas públicas em 360 px não podem
rolar para o lado nem cortar o que passa da borda, no Chrome e no Safari. Ele falha com a página inicial antiga (acusa o
selo e o título cortados) e passa com a nova.

**Três testes que falhavam no Safari por defeito deles mesmos** (já na `main`, ver o pente fino da semana), ajustados para
os testes ficarem verdes também no WebKit:
- os de CSP reconhecem o aviso do bloqueio de propósito, que o Safari escreve sem o resumo;
- o simulador da demonstração reconhece o registro de uso por `sendBeacon`, cujo corpo o Safari do Playwright não mostra. A
  explicação "consulta prévia (OPTIONS)" do pente fino da semana estava errada;
- o `index_csp.mjs` toca de novo no "Começar a conversa" quando o primeiro toque não chega ao formulário (3 falhas em 4 na `main`).

O `central_acoes.mjs` no Safari continua instável, como já está na #203.

**Testes antes do PR:** `verificar_site.mjs` tudo certo (39 páginas); `testes_tela.mjs` 32 de 32 no Chrome e 32 de 32 com `NAVEGADOR=webkit`.

Nada ficou para a #203.

## O que conferir no S26 e no iPad depois do Merge

1. **S26 (Chrome):** abra `rxsync.com.br`. O selo, o título e o botão "Testar 7 dias grátis, sem cartão" aparecem
   inteiros, com o botão numa linha só. Se o celular guardou a página antiga, puxe para baixo para recarregar.
2. **S26:** role até os planos e toque em "Anual": a página não anda para o lado. Role até o fim: o botão do menu (as três
   linhas) continua no canto direito do topo.
3. **S26:** abra os Termos (rodapé › Termos de Uso). A tabela de preços rola só dentro dela, com o dedo, e o resto da
   página fica parado.
4. **S26 com a letra maior** (Configurações › Tela › Tamanho e estilo da fonte, um pouco maior): repita o passo 1, e a
   página não pode andar para o lado. Se o Chrome estiver com "escurecer sites" ligado, o site continua branco.
5. **iPad:** a página inicial e o painel continuam iguais a antes.
