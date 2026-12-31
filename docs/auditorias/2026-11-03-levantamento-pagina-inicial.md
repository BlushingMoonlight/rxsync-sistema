# Levantamento da página inicial (`rxsync/index.html`) antes da revisão de texto

- **Data:** 03/11/2026.
- **Base:** `rxsync` 4823f84 (main), `rxsync-sistema` 53477b5 (main).
- **O que é:** só levantamento. Nada foi mudado em nenhum repositório. Não há texto novo nem proposta de design.
- **Para que serve:** preparar a revisão de texto que vem depois. Nela:
  - os textos ficam mais curtos;
  - a seção "Sua equipe no controle" sai;
  - "O problema" entra dentro da calculadora;
  - as Dúvidas caem para 12 a 15 perguntas;
  - "Para você" (`#gestao`) vira uma seção sobre o Painel;
  - o design e a ordem das seções continuam.
- **O que foi lido:**
  - o `CLAUDE.md` dos dois repositórios;
  - o `docs/mapa/site.md`;
  - o `index.html` inteiro (2.224 linhas): cabeçalho, estilo, dados estruturados, corpo e script;
  - o `assets/consentimento.js`;
  - o `verificar_site.mjs` e os testes de tela que abrem a página;
  - os Termos v8;
  - o `docs/decisoes.md`;
  - o `docs/front/guias-fontes.md`;
  - os workflows 40 e 41;
  - os 6 guias publicados, a página do anúncio e a demonstração.
- **Como ler as referências:** "linha N" é do `rxsync/index.html`, salvo quando outro arquivo é citado.

**Uma correção ao pedido:** as Dúvidas têm **24 perguntas**, não 25: 6 em Atendimento, 4 em Agenda, 5 em Começar, 5 em Preço e contrato e 4 em WhatsApp e dados (linhas 1471 a 1575). O FAQPage dos dados estruturados também tem 24 (linhas 720 a 918). Conferi por programa: perguntas e respostas são **idênticas** nos dois lugares. Nenhum teste confere isso; só o `verificar_site.mjs` faz a conferência equivalente nos guias.

---

## Resumo do que mais pesa na revisão

1. **Três afirmações contradizem o sistema ou os Termos:**
   - **Os lembretes não saem "de noite".** O topo diz que a assistente "manda os lembretes, de dia, de noite e no fim de semana" (linha 967). O código manda o lembrete das 8h às 20h, a retomada das 9h às 20h e o relacionamento das 9h às 18h (DEC-195; `docs/mapa/atendimento.md`, linhas 59 e 125).
   - **"Fora do horário comercial 41%"** no exemplo de Resultados (linha 1258) é um número que o painel não tem. Os indicadores reais estão em `painel/fonte/06_hoje.js`, por volta da linha 125.
   - **O Essencial anuncia "Integração com o Reservio"** (linha 1338). Isso é verdade no código, mas os Termos v8 não citam o Reservio, e o Anexo I, item 2, diz que o Essencial é "sem integração com Sistema de Gestão de terceiros".
2. **"Horário comercial" aparece em dois lugares, sem dizer o horário** (FAQ "Posso perder o meu número?", linha 1562, e o exemplo de Resultados). A DEC-195 manda escrever o horário de cada mensagem.
3. **O formulário de demonstração tem uma lista de sistemas diferente da do painel** (linhas 1607 a 1614). O formulário tem Amplimed e Clínica nas Nuvens; o painel tem Reservio e Clinicorp (DEC-197).
4. **O teste grátis libera tudo do Gestão (DEC-166), e a página não diz isso.** Ela tem um botão "Começar 7 dias grátis no Essencial" (linha 1164) e "Testar o Essencial grátis" (linha 1333).
5. **Repetições:** "7 dias grátis, sem cartão" aparece em 12 lugares. "Os 7 dias contam a partir do dia em que ela entra no ar" aparece em 4. "Só o administrativo" aparece em 6. "Passa para a equipe" aparece em 7 (seção 3).
6. **O que quebra se mexer:**
   - os eventos e as conversões ficam presos a ids e atributos `data-*` (seção 1.1);
   - o FAQPage precisa mudar junto com as Dúvidas (seção 1.2);
   - o `#planos`, o `#precos` e o `#duvidas` recebem links do contratar, dos guias e da página do anúncio (seção 1.3);
   - o resumo SHA-256 do script muda com qualquer texto dentro do `<script>` (seção 1.4);
   - o `verificar_site.mjs` lê preços e uma frase de exemplo (seção 1.5).
   - **Nada aponta para `#gestao` nem para `#controle`, e nenhum botão de contratação fica dentro delas:** tirar "Sua equipe no controle" não quebra link nem a origem do clique.
7. **O tamanho:** a página tem 21.259 px no celular (cerca de 25 telas). A seção mais longa é "O que a assistente faz", com 3.389 px; depois vêm Planos, com 3.324 px, e "Para você", com 1.747 px (seção 1.7).

---

## 1. O que depende da página e quebra ou muda se mexermos nela

### 1.1 Analytics: eventos, Consent Mode, ids e conversões

**Como a medição liga (`assets/consentimento.js`):**
- **id do GA4:** `G-G5ZS8DRHNM` (linha 13).
- **nada antes do "Aceitar":** o `gtag()` da página descarta os eventos e nenhum cookie do Google é gravado (linhas 2 a 4). A escolha fica em `localStorage['rx_cookies']`.
- **Consent Mode básico (DEC-191):**
  - `consent default` com tudo `denied` e depois `update` com `analytics_storage`, `ad_storage` e `ad_user_data` como `granted` (linhas 65 e 66);
  - `ad_personalization` fica **sempre** `denied`;
  - o gclid e as UTMs de chegada ficam na aba (`rx_chegada`) e vão no primeiro `config` (linhas 68 a 71).
- **Google Ads:** **não há tag do Google Ads no site** (nenhum `AW-` no repositório). A DEC-191 descartou a tag: o Ads importa os eventos-chave do GA4. A conversão principal é o `sign_up`, e o `purchase` é secundário. Os dois ficam no `contratar.html` (linhas 574 e 785), **não** na página inicial. Mexer na página inicial não muda as conversões.

**Os eventos que a página manda (todos pelo `evento()` da linha 1675):**

| Evento | Onde (linha) | Depende de |
|---|---|---|
| `click_cta` (`event_label` = o `data-cta` ou "`<origem>_testar_gratis`") | 1681, 1710, 1807 | `data-cta="hero_testar_assistente"` (link "Ou converse com a assistente agora") e `data-cta="faq_perguntar_chat"` (linha 1577) |
| `iniciar_teste` (plano, ciclo, origem) | 1711 e 1719 | `data-teste` + `data-origem` e `data-contratar` + `data-rotulo`. O comentário da linha 1707 ainda diz "Marque iniciar_teste como conversão no Google Ads", o que está desatualizado: pela DEC-191, a principal é o `sign_up` |
| `click_cta_plano` | 1718 | `data-contratar="essencial"` (linha 1333) e `data-contratar="gestao"` (linha 1359) |
| `trocar_ciclo` | 1734 | `button[data-ciclo]` (linhas 1322 e 1323) |
| `click_cta_form` | 1738 | `data-form-plano` ("Prefiro falar com uma pessoa", linha 1091; Enterprise, linha 1384; "Peça uma demonstração", linha 1201) |
| `abrir_chat_demo` | 1754 | `data-abre-chat` (2 lugares). O `consentimento.js` manda também `abrir_chat` (linha 145) |
| `generate_lead` (`value: 299` escrito à mão) | 1841 a 1849 | o envio do `#formDemo`. O `value` não é conferido pelo `verificar_site.mjs` |
| `usar_calculadora` | 1936 | `#c-msgs`, `#c-taxa` e `#c-valor` |
| `scroll_depth` (25, 50, 75 e 90%) | 2037 | a altura da página: **encurtar a página muda o que cada marco mede** |
| `mini_teste_inicio`, `mini_teste_mensagem`, `mini_teste_limite` e `mini_teste_agendou` | 2081, 2155, 2157 e 2213 | os ids `mt*` do teste ao vivo |

**A origem do clique vai ao cadastro** (`sql/073`, `origem_clique`, e a Central mostra):
- é o `data-origem` dos links de contratação, que a página acrescenta ao endereço (linhas 1695 a 1702);
- os valores de hoje são `topo`, `menu_mobile`, `hero`, `mini_teste`, `calculadora`, `como_funciona` e `final`, mais `planos`, que vem pelo `irParaContratacao`;
- **nenhum botão de contratação fica em `#gestao` nem em `#controle`.**

**Outros dois efeitos:**
- o código `?ref=PX-XXXXX` da prospecção (DEC-111) é guardado na aba e acrescentado a todo link `/contratar.html` (linhas 1689 a 1705);
- o mapa do site está desatualizado aqui: `docs/mapa/site.md`, linha 51, cita os eventos `teste_registrado` e `contratacao_registrada`, que não existem mais. O `contratar.html` manda `begin_checkout`, `checkout_etapa_*`, `link_pagamento_exibido`, `pagamento_confirmado_na_pagina`, `sign_up` e `purchase`.

### 1.2 SEO

**As metas do cabeçalho:**

| Item | Linha | Hoje |
|---|---|---|
| `<title>` | 14 | "Secretária virtual com IA no WhatsApp para clínicas \| RXSync" |
| `description` | 15 | "…atende pacientes no WhatsApp 24h, marca consultas e manda lembretes. 7 dias grátis, sem cartão. A partir de R$ 299/mês." |
| `robots` | 17 | `index, follow` |
| `canonical` | 25 | `https://rxsync.com.br/` |
| Open Graph e Twitter | 28 a 43 | título "…marca consultas no WhatsApp, 24 horas", a imagem `assets/og-rxsync.png` (1200×630) e o `og:image:alt`. O `verificar_site.mjs` exige essas metas nas páginas públicas, e o `site_identidade.mjs` abre a página para conferir |
| Search Console | 20 e 21 | a meta está comentada; a verificação é pelo arquivo HTML na raiz (DEC-191) |

**A ordem dos títulos:**
- 1 `h1` (linha 966);
- um `h2` por seção: as linhas 1022, 1115, 1140, 1176, 1212, 1242, 1285, 1301, 1319, 1461 e a chamada final, mais o `h2` dos Depoimentos, escondidos (linha 1445);
- os `h3` ficam dentro das seções. As perguntas das Dúvidas são `<button>`, não títulos.
- **O que a revisão muda nos títulos:**
  - tirar "Sua equipe no controle" tira um `h2`;
  - pôr "O problema" dentro da calculadora junta dois `h2` (linhas 1115 e 1140);
  - os dois `h3` dos números (linhas 1121 e 1127) mudam de lugar.

**Os dados estruturados** (`<script type="application/ld+json">`, linhas 608 a 918, num `@graph`):
- **Organization** (`#organizacao`): nome, `alternateName`, e-mail, `taxID`, a cidade Florianópolis/SC (DEC-175).
- **WebSite** (`#site`).
- **SoftwareApplication** (`#app`), com `description` e `offers`: Essencial e Gestão mensais (299 e 599), a Implantação completa (999) e os anuais à vista (2990 e 5990), nas linhas 656 a 714.
  - O `verificar_site.mjs` (linhas 324 a 328) **bloqueia** um preço do JSON-LD que não esteja no `scripts/precos_oficiais.json`.
- **FAQPage** (linhas 720 a 918): as 24 perguntas, com a resposta inteira.
  - **Tirar perguntas da página exige tirar as mesmas do FAQPage.** O Google só mostra o que está visível; uma pergunta no FAQPage sem par na página viola as regras dele.
  - Com 12 a 15 perguntas, o resultado enriquecido fica com menos itens.
  - Nenhum teste confere que o FAQPage é igual às Dúvidas da página. Hoje é igual, conferido por programa neste levantamento.

**O sitemap e o robots:**
- `sitemap.xml`: a página inicial com `lastmod` 2026-11-02. O `verificar_site.mjs` (linhas 425 a 432) **avisa**, sem bloquear, quando a página muda e o `lastmod` não.
  - Hoje o aviso já aparece: o `index.html` mudou em 03/11, na correção do destaque do gráfico (pente fino da camada 3).
- `robots.txt`: `Allow: /` e o endereço do sitemap. Nada nele depende do texto.
- A página do anúncio e a demonstração ficam fora do sitemap; o `verificar_site.mjs` bloqueia (linhas 421 a 423).

### 1.3 As âncoras e quem aponta para elas

**As âncoras de hoje:**
- seções: `#teste-ao-vivo`, `#problema`, `#calculadora`, `#como-funciona`, `#recursos`, `#gestao`, `#controle`, `#seguranca`, `#planos`, `#depoimentos` (escondida), `#duvidas` e `#contato`;
- `<span class="ancora">`, nomes antigos guardados: `#dores` (linha 1111), `#solucao` (1208), `#integracoes` (1281, dentro de `#controle`), `#precos` (1315) e `#faq` (1457);
- outros: `#topo`, `#conteudo` e `#fatos`.

**Quem aponta para elas:**

| Quem | Aponta para | Prova |
|---|---|---|
| Menu do computador e do celular | `#teste-ao-vivo`, `#como-funciona`, `#recursos`, `#seguranca`, `#planos` e `#duvidas` | linhas 929 a 934 e 944 a 949 |
| Rodapé | os mesmos 6 | linhas 1644 a 1649 |
| "Peça uma demonstração" | `#contato` | linha 1201; o `scrollToForm` usa `#contato`, `#plano` e `#nome` (linhas 1737 a 1748) |
| `contratar.html`, "Voltar aos planos" | `/#precos` (o span dentro de `#planos`) | `contratar.html`, linhas 73 e 403 (com `?ref=`) |
| Guias: o molde e as 7 páginas montadas | `/#teste-ao-vivo`, `/#como-funciona`, `/#recursos`, `/#seguranca`, `/#planos` e `/#duvidas`, 3 vezes cada (topo, menu e rodapé) | `guias/_fonte/molde.html`, linhas 46 a 96 |
| Página do anúncio | `/#planos` ("Ver os planos") e `/#teste-ao-vivo` | `assistente-whatsapp-clinica/index.html`, linhas 70 e 90 |
| `guias_montar.mjs` | insere "Guias" logo depois do texto exato `<a href="#duvidas">Dúvidas</a>` no menu, no menu do celular e no rodapé, e o `<style data-guias>` antes do `</head>`. **Se esse texto mudar, a montagem dos guias para com erro** | `scripts/guias_montar.mjs`, linhas 233 a 243 |
| Página de teste do cliente e chat | `/?suporte=1` abre o chat sozinho | `teste.html`, linha 57; `assets/consentimento.js`, linhas 112 e 168 |
| E-mails dos workflows | só a raiz (`rxsync.com.br`, o rodapé dos e-mails); **nenhum** aponta para uma âncora da página | busca em `n8n/*.json` e `sql/*.sql` |
| Central, painel e demonstração | **nenhum** link para a página inicial ou para as âncoras dela (a demonstração é `demo/clinica/`, com `noindex`) | busca em `central/fonte`, `painel/fonte` e `demo/clinica` |
| Mapa (`docs/mapa/funcionalidades.md`) | cita `index.html#calculadora`, `#contato`, `#depoimentos`, `#duvidas`, `#planos` (2 vezes) e `#seguranca` | documento interno; muda junto se uma âncora sair |

**O que a revisão pede, contra essa tabela:**
- **`#gestao`, `#controle` e `#integracoes`:** ninguém aponta para elas, nem o menu, nem o rodapé, nem outra página.
- **`#problema` e `#dores`:** também não têm link. Se "O problema" entrar na calculadora, essas duas âncoras podem sair sem quebrar nada.

### 1.4 A regra de segurança (CSP)

- **A regra:** linha 5, gravada pelo `node scripts/csp.mjs` (a entrada `index.html` fica em `scripts/csp.mjs`, linha 50).
- **`script-src`:** tem **um** resumo SHA-256, o do único `<script>` sem atributo (linhas 1673 a 2221), mais `'self'`, o Google Tag Manager e `app.rxsync.com.br` (o chat).
  - O JSON-LD (`type="application/ld+json"`) não entra no resumo: o `csp.mjs` só resume `<script>` sem atributo (linha 74).
- **`style-src`:** `'self' 'unsafe-inline'`. Os `<style>` (linhas 49 a 605, mais o `data-guias` da linha 919) **não** têm resumo, então mudar o estilo não muda a regra.
- **O que obriga a rodar `node scripts/csp.mjs` de novo:**
  - qualquer mudança dentro do script das linhas 1673 a 2221;
  - por exemplo, os textos que o script escreve: "Pedido recebido!" (linhas 1900 e 1901), as mensagens de erro do formulário (1868 a 1903), as do teste ao vivo, o "1 consulta paga" da calculadora (1935) e os rótulos do `scrollToForm`;
  - **o texto em HTML fora do script não mexe na regra.**
- **Quem confere:**
  - o `verificar_site.mjs` acusa regra desatualizada;
  - o `index_csp.mjs` abre a página com a regra ligada e confere que nada é bloqueado.

### 1.5 O `verificar_site.mjs` e os testes de tela que leem a página

**O `verificar_site.mjs`:**

| Regra | Linhas | O que lê no `index.html` |
|---|---|---|
| **Preços** (bloqueia) | 286 a 328 | os pares `data-mensal="299" data-anual="269,10"` dos cartões (1331 e 1357); a frase "12x de R$ … ou R$ … à vista" (1332 e 1358); qualquer "Implantação completa … R$ NNN" com até 80 letras entre os dois (1417, 1540 e o JSON-LD); a frase "Essencial custa R$ NNN por mês" (hoje não existe na página: a regra fica sem efeito); a conta `Math.ceil(299 / val)` da calculadora (1934); e os `"price"` do JSON-LD |
| **Palavras do CFM** (bloqueia; regra 22, P9) | 476 a 500 | todo o texto visível, as strings do script e o JSON-LD: "melhor", "garante", "100%", "nunca erra", "substitui a secretária", "sem risco de bloqueio" e "aprovado pelo CFM". A única exceção ligada à página é a frase "Qual fica melhor?" da conversa de exemplo do topo (linha 989; exceção da linha 482). **Se essa frase mudar de forma, a exceção deixa de valer e o "melhor" passa a bloquear.** A FAQ "Minha secretária vai ficar sem função?" (linha 1489) passa porque não tem "substitui a secretária" |
| **Caminhos de toque** (bloqueia) | 591 a 600 | todo "X › Y" escrito precisa existir na `scripts/caminhos_validos.json`. Hoje a página não tem nenhum caminho do painel; se a seção nova do Painel citar um, ele é conferido |
| **Atributo repetido** (bloqueia) | 503 a 510 | tags do HTML |
| **Identidade e prévia** (bloqueia) | 243 a 262 | favicon, ícone de 180 px, `theme-color` branco, `og:*` e `twitter:*` |
| **Sitemap** (avisa) | 425 a 432 | o `lastmod` da página inicial |
| **"Fluxo e design" no PR** (avisa) | 461 a 472 | o PR que muda `index.html` precisa da seção preenchida |
| **Prazos** | — | o `verificar_site.mjs` **não** confere prazos (7 dias, 15 dias, 30 dias), horários (9h às 18h) nem limites (5.000 mensagens, 3 pessoas). Esses números ficam só no texto |

**Os testes de tela que abrem a página inicial:**

| Teste | O que lê |
|---|---|
| `index_csp.mjs` | `#mobile-menu-btn`, `#mobile-menu`, `#faq-tab-3`, `#faq-panel-3` com `[data-faq]`, `button[data-ciclo="anual"]`, `[data-contratar="gestao"]`, `[data-form-plano="Enterprise"]`, `a[data-form-plano][data-parar]`, `[data-teste="essencial"][data-origem="calculadora"]`, `[data-abre-chat]` e `[data-cookies]`; o teste ao vivo (`#mt_especialidade`, `#mt_clinica`, `#mt_profissionais`, `#mt_telefone`, `#mtBtn`, `#mtTeste`, `#mtTexto` e `#mtEnv`); o formulário (`#nome`, `#clinica`, `#email`, `#telefone`, `#btnFormDemo` e o texto "Pedido recebido!"); o aviso de cookies (`.rxc-aviso`, botão "Aceitar"); e o chat (`iframe.woot-widget-holder`). **Se a pergunta da aba 3 (Preço e contrato) sair, o teste muda** |
| `site_celular.mjs` | a página a 360 px sem rolar para o lado, `.hero .palco` visível e `.hero h1 em .l` sem desenho com "reduzir movimento" (linhas 57 e 64); também confere que a barra `#barraM`, que saiu, não volta |
| `guias_telas.mjs` | "Guias" em `.nav a` e `#mobile-menu a` e a largura do menu em 360, 1024 e 1280 px (linhas 112 a 116) |
| `consentimento_token.mjs` | abre `/` e confere que `?t=` e `?ref=` não vão ao Google |
| `contratar_fluxo.mjs` | "Voltar aos planos" volta para `/` (linha 113) |
| `site_identidade.mjs` e `documentos_csp.mjs` | ícones, prévia e a regra, sem ler textos |

### 1.6 O teste ao vivo (workflow 40), o formulário (workflow 41), o chat e os cookies

- **Teste ao vivo** (linhas 1018 a 1104; script nas linhas 2046 a 2216):
  - chama `POST /webhook/mini-teste-iniciar` e `/mini-teste-mensagem` com o cabeçalho `x-rxsync-origem`;
  - as 14 especialidades do `<select>` (linhas 1042 a 1055: `clinica_geral` … `psiquiatria`) **são as 14 que o workflow 40 conhece**, conferido uma a uma;
  - o limite de 5 mensagens vem do servidor (`restantes: 5`) e aparece na página em 3 lugares (linhas 1023, 1072 e 1522);
  - mudar o texto do formulário não mexe no workflow; mudar o `value` de uma especialidade quebra o teste.
- **Formulário de demonstração** (linhas 1597 a 1626; script nas linhas 1853 a 1909):
  - chama `POST /webhook/formulario-site` (workflow 41) com `nome`, `clinica`, `email`, `telefone`, `software_gestao`, `plano_interesse` e `pagina`;
  - o workflow 41 aceita qualquer texto em `software_gestao` e `plano_interesse` (até 60 letras). Mudar a lista de sistemas não quebra o servidor; muda o que aparece na Central (Crescimento), em `pedidos_demonstracao`;
  - a resposta da página ("Vamos chamar você no WhatsApp informado em dias úteis, das 9h às 18h.", linha 1901) fica dentro do script e muda o resumo da CSP.
- **Chat:**
  - não carrega sozinho (DEC-112): carrega no toque do botão do `consentimento.js`, no "Pergunte no chat" (`data-abre-chat`, linha 1577) ou com `?suporte=1`;
  - a regra libera `app.rxsync.com.br` no script, na janela, no `connect` (com `wss`) e nas imagens.
- **Cookies:** o aviso e o "Preferências de cookies" do rodapé (`data-cookies`, linha 1660) vêm do `consentimento.js` e do `assets/css/consentimento.css`. Nenhum texto do aviso fica no `index.html`.

### 1.7 O peso da página

- **O que o navegador baixa, sem o Google e sem o chat:** 8 arquivos, iguais a 390 e a 1280 px, com 268 KB, ou **126 KB comprimidos**.
  - o `index.html`: 171 KB, ou 38 KB comprimido;
  - 3 Inter de cerca de 24 KB cada;
  - a Figtree 600, com 11 KB;
  - o `consentimento.js`, com 11 KB (4 KB comprimido).
- **Dentro do `index.html` (175.160 bytes):**
  - estilo: 44,7 KB;
  - script: 30,6 KB;
  - **desenhos SVG escritos na página: 25,4 KB em 118 `<svg>`** (os ícones se repetem a cada recurso e a cada item);
  - JSON-LD: 14,2 KB (o FAQPage repete o texto inteiro das 24 respostas);
  - o resto é marcação e texto: cerca de 60 KB.
- **Altura da página, medida a 390, 820 e 1024 px:**

| Seção | 390 px | 820 px | 1024 px |
|---|---|---|---|
| Topo (`hero`) | 1.252 | 1.251 | 867 |
| Faixa (`fatos`) | 238 | 141 | 101 |
| Teste ao vivo | 1.352 | 1.020 | 990 |
| O problema | 1.072 | 854 | 738 |
| Calculadora | 1.259 | 1.022 | 873 |
| Como funciona | 1.418 | 1.187 | 876 |
| O que a assistente faz (`recursos`) | **3.389** | 2.022 | 1.806 |
| Para você (`gestao`) | 1.747 | 1.526 | 1.027 |
| Sua equipe no controle (`controle`) | 1.257 | 855 | 751 |
| Segurança | 1.564 | 1.223 | 975 |
| Planos | **3.324** | 2.669 | 1.906 |
| Dúvidas | 915 | 807 | 880 |
| Chamada final e formulário (`contato`) | 1.566 | 1.097 | 808 |
| Rodapé | 837 | 815 | 464 |
| **Página inteira** | **21.259** | — | 12.846 em 1280 px |

- No celular, as Dúvidas ocupam pouco porque as abas mostram só uma de cada vez.

---

## 2. O que está desatualizado ou contradiz o sistema de hoje

**Legenda:** ✅ confere · ⚠️ confere em parte, ou falta dizer algo · ❌ contradiz.

| # | Afirmação (linha) | Situação | Prova |
|---|---|---|---|
| 1 | Topo: "manda os lembretes, de dia, de noite e no fim de semana" (967) | ❌ para os lembretes | lembrete das 8h às 20h, no fuso da clínica (workflow 11; `docs/mapa/atendimento.md`, linha 125). Responder e marcar acontecem a qualquer hora; o lembrete, não |
| 2 | FAQ "Posso perder o meu número?": "as mensagens automáticas vão só para quem já conversou com a clínica, em horário comercial" (1562 e FAQPage, linha 887) | ⚠️ | DEC-195: o código manda o lembrete das 8h às 20h, a retomada das 9h às 20h e o relacionamento das 9h às 18h. "Horário comercial" é o que os Termos v8 dizem (Anexo I, item 1, e 10.5) e vai mudar na próxima versão |
| 3 | Exemplo de Resultados: "Fora do horário comercial 41%" (1258) | ❌ | o painel não tem esse indicador. Os de Resultados são Conversas, Marcadas pela assistente, Marcadas pela equipe, Taxa de agendamento, Tempo da 1ª resposta, Confirmaram presença, Cancelamentos, Taxa de faltas, lista de espera e notas (`painel/fonte/06_hoje.js`). Os outros 3 números do exemplo têm par no painel ("Conversas atendidas", "Consultas marcadas", "Presenças confirmadas") |
| 4 | Essencial: "Integração com o Reservio" (1338) | ⚠️ contra os Termos | no código vale em todos os planos (`func_reservio` não está na `rx_recursos`; `docs/mapa/planos.md`, linha 71; DEC-173). Os Termos v8 **não citam o Reservio**, e o Anexo I, item 2, diz "Plano Essencial … sem integração com Sistema de Gestão de terceiros". A página também não diz que a API do Reservio pede o plano Pro dele (o painel diz) |
| 5 | Gestão: "Em implantação, sem custo extra quando chegar: integração com o sistema de gestão que tenha API aberta e acompanhamento de orçamentos" (1374) | ✅ | Termos v8, Anexo I, itens 3 e 3.1 ("em implantação", não exigível; quem é do Gestão pode ir para o Essencial). Não existe no código (`docs/mapa/funcionalidades.md`, A6 e 4.38; nenhum workflow fala de orçamento). Ao lado do Reservio "pronto" no Essencial, os dois textos se confundem: um é integração com agenda de terceiros, o outro com sistema de gestão |
| 6 | Formulário: lista de sistemas iClinic, Amplimed, Doctoralia (Agenda), Feegow, Clínica nas Nuvens, "Não uso", "Outro" (1607 a 1614) | ⚠️ | diferente da lista do painel desde a DEC-197 (Reservio, iClinic, Doctoralia, Feegow, Clinicorp, Outro). **Falta o Reservio, que é o único que conecta.** O workflow 41 aceita qualquer valor |
| 7 | FAQ "Como faço ajustes…": "Com a nossa equipe, você tem uma rodada de ajustes no 1º mês; depois, os ajustes são pelo painel" (1526) | ⚠️ | a rodada está nos Termos v8, Anexo I, item 1 (todos os planos). Mas a Implantação completa (DEC-182; Termos 4.5) dá **1 ano** de suporte no WhatsApp para mudanças, e a FAQ não lembra disso: para quem contrata a Implantação, o "depois, pelo painel" não vale |
| 8 | Essencial: "Treinamento da equipe (até 90 minutos)" e "Profissional da RXSync responsável pela sua conta" (1347 e 1348) | ✅ no contrato · fora do sistema | Termos v8, Anexo I, item 1: "Sessão inicial de treinamento da equipe (remota, até 90 minutos) e 1 (uma) rodada de ajustes finos no primeiro mês" e "Profissional responsável pela conta, acessível por canal direto no horário de suporte". Não há registro no sistema: é o Jean (`docs/mapa/funcionalidades.md`, A8). No mapa, `docs/mapa/site.md`, linha 206, ainda descreve o treinamento e a rodada como parte da implantação de R$ 999 (DEC-164, substituída pela DEC-182) |
| 9 | Implantação completa: "No teste grátis, só é cobrada se você continuar, junto com a primeira mensalidade" (1423 e 1540) | ✅ | DEC-182 (D5); Termos v8 4.5 e 4.11: "não é cobrada durante o Teste e passa a ser devida na continuidade … como a implantação já foi concluída e utilizada durante o Teste, a confirmação da continuidade vale como a aprovação". A página não diz que o serviço é feito durante o teste e que a confirmação de continuar vale como a aprovação. O suporte de 1 ano é "em dias úteis" (4.5); a página não diz |
| 10 | "Comece com 7 dias grátis em qualquer plano" (1320); "Testar o Essencial grátis" (1333); "Começar 7 dias grátis no Essencial" (1164) | ⚠️ | DEC-166: no teste, a clínica usa **tudo do Gestão**, qualquer que seja o plano; no fim, é avisada do que o plano escolhido não inclui. A página não diz isso, e o botão da calculadora leva ao Essencial |
| 11 | "Os 7 dias contam a partir do dia em que ela entra no ar" (973, 1195, 1522 e 1590) | ✅ | Termos v8 4.11; DEC-166 |
| 12 | "Sem cartão" | ✅ | o `contratar.html` não pede cartão no teste |
| 13 | Planos: R$ 299, R$ 599, 12x de R$ 269,10 e R$ 539,10, R$ 2.990 e R$ 5.990 à vista, Implantação R$ 999, "até 2 meses grátis" (1323) e "12 meses pelo preço de 10" | ✅ | `scripts/precos_oficiais.json` (o `verificar_site.mjs` confere). "Até 2 meses": à vista são 10 mensalidades; em 12x, cerca de 1,2 mês |
| 14 | Calculadora: "1 consulta paga a mensalidade do Essencial (R$ 299)" (1163) e `Math.ceil(299 / val)` (1934) | ✅ | o `verificar_site.mjs` confere o número da conta, mas **não** o "R$ 299" do texto da linha 1163 (a regra procura "Essencial custa R$ NNN por mês", que não existe) |
| 15 | `generate_lead` com `value: 299` (1847) | ⚠️ | valor escrito à mão, fora da conferência de preços |
| 16 | "8 em cada 10 consumidores brasileiros preferem falar com empresas por mensagem", com fonte da Meta e do BCG (1120 a 1123) | ✅ com limite | `docs/front/guias-fontes.md`, F-31: a citação é literal; o limite é que a pesquisa é do dono do WhatsApp, sem método nem data, e não é sobre saúde. DEC-111 (linhas 1200 e 1201) manteve o número |
| 17 | "25% menos faltas … Numa revisão de 21 estudos, as faltas caíram de 21% para 15%", BMJ Open 2016 (1126 a 1129) | ✅ com limite | F-01: risco relativo de 0,75 (15% contra 21%); 21 artigos na análise principal. O limite: SMS, não WhatsApp; estudos de 2005 a 2015, nenhum do Brasil |
| 18 | "Pronta para a Resolução CFM nº 2.454/2026 … em vigor desde agosto de 2026, classifica a IA de agendamento como de baixo risco e pede que o paciente saiba que não fala com uma pessoa" (1306); FAQ do CFM (1574) | ✅ com nuance | F-21: publicada em 27/02/2026, em vigor 180 dias depois, em **26/08/2026**; Anexo II dá "sistemas de IA para agendamento de consultas" como exemplo de baixo risco. A resolução pede que o paciente seja informado (art. 5º, § 1º; art. 11). O guia do CFM lembra: "baixo risco ainda pede avaliação", e houve contestação na Justiça, o que a página não cita. A frase "Pronta para" fica perto do limite do "aprovado pelo CFM" (P9), sem bater na regra |
| 19 | "Os dados são apagados 15 dias depois do fim do contrato ou do teste" (1307 e 1544) | ✅ com ressalva | Termos 4.12 e Política. Os contatos do Chatwoot de paciente de outra clínica ou de número de clínica ficam por proteção (DEC-149) |
| 20 | "Sua equipe assume … fica em silêncio … (o padrão é 2 horas)" (1288) | ✅ | `pausa_humano_horas`, padrão "2 horas" (`painel/fonte/04_campos_dados.js`) |
| 21 | Lembretes "48 horas antes, na véspera, na manhã do dia ou 3, 2 ou 1 hora antes" (1508) | ✅ | `lembrete_horarios`: 48, 24, "M" (às 8h), 3, 2 e 1; padrão 24 e 2 |
| 22 | "Exporta para Google Agenda, Outlook e iPhone e importa a sua agenda atual por planilha" (1291 e 1500) | ✅ | `painel/fonte/07_agenda.js`, linhas 51 e 419 a 443 (.ics); a importação da agenda fica em Ajustes da agenda › Integração e planilhas |
| 23 | "Até 3 pessoas da equipe no painel" (1344, 1371, 1391 e 1407) | ✅ | `sql/051`, linha 265 |
| 24 | Instruções extras: 500, 2.000 e 10.000 letras (1345, 1372 e 1393) | ✅ | `rx_recursos` (`sql/068`); Termos v8, Anexo I, itens 2 a 4 |
| 25 | "Até 5.000 mensagens por mês … cerca de 166 por dia … só cobramos a mais se você aceitar por escrito" (1346, 1433 e 1552) | ✅ | Termos v8, Anexo I, item 1; 5.000 ÷ 30 = 166,7 |
| 26 | Importação de pacientes: "não duplica ninguém e permite desfazer em até 7 dias. Paciente importado só recebe mensagem automática depois de escrever para a clínica" (1512) | ✅ | Termos v8, Anexo I, item 3; auditoria de 23/10 (desfazer em 7 dias) |
| 27 | "Formulário guiado … cerca de 10 minutos" (1189 e 1518) | ✅ | `onboarding.html`, linhas 27 e 134 ("Uns 10 minutos"); são 7 etapas |
| 28 | "O responsável técnico da clínica aprova o conteúdo" (1189) | ✅ | `onboarding.html`, linhas 379 a 382 e 500 a 504 (cláusula 9.2) |
| 29 | Avaliação no Google "qualquer que seja a nota. Nota baixa avisa você na hora" (1228) | ✅ | Termos v8, Anexo I, item 3; DEC-026 |
| 30 | "Retoma conversas paradas … uma vez só" (1221) | ✅ | Termos v8, Anexo I, item 1 (padrão de 3 horas; o horário, ver o item 2 desta tabela) |
| 31 | "Mensal: cancele com 30 dias de aviso, sem multa"; anual "paga a diferença para o preço do mensal" (1430 e 1548) | ✅ com nuance | DEC-182 (D4). A DEC-196 (D-01) mostra que, antes de ir ao ar, o contrato termina no dia em que a clínica confirma: o "30 dias de aviso" não vale para quem ainda não foi ao ar |
| 32 | "7 dias para desistir, com devolução do que pagou" (1428 e 1548) | ✅ | Termos v8 4.8 (o prazo conta da continuidade, quando houve teste) |
| 33 | "Suporte … de segunda a sexta, das 9h às 18h" (1591) e "dias úteis, das 9h às 18h" (1901) | ✅ | Termos v8, Anexo III, item 1 ("exceto feriados nacionais") |
| 34 | "Recomendamos um número reserva: se houver bloqueio, começamos a reconexão nele em até 1 dia útil depois de termos acesso ao aparelho" (1562) | ✅ | Termos v8 10.4 e Anexo III, item 7 ("em até 1 (um) dia útil do recebimento da solicitação e do acesso ao aparelho/linha"); DEC-111 |
| 35 | Enterprise: API, envio pelo WhatsApp da clínica e avisos automáticos (1388 a 1390) | ✅ | workflows 26 a 28; Anexo I, item 4 (escopo em proposta) |
| 36 | Rodapé: "© 2026 RXSync Tecnologia e Automação em Saúde — CNPJ …", "Feita em Florianópolis/SC" (1665 e 1666) | ✅ com risco aceito | DEC-175; o Decreto 7.962/2013 pede endereço (risco aceito, `docs/mapa/site.md`, ponto de atenção 7) |
| 37 | Comentário do script: "Marque iniciar_teste como conversão no Google Ads" (1707) | ⚠️ | a DEC-191 fez do `sign_up` a conversão principal; o comentário é público, mas não aparece na tela |
| 38 | `docs/mapa/site.md`, linhas 31 a 53 e 190 a 216 | ⚠️ (mapa) | descreve a Implantação da DEC-164 (linha 206) e eventos que não existem mais (linha 51); muda no PR da revisão |

**Afirmações conferidas que não precisam de nada:** o resto dos recursos (linhas 1217 a 1232), a lista e a comparação dos planos (linhas 1336 a 1411) e as respostas não citadas acima conferem com o código e com o Anexo I.

---

## 3. As repetições: cada ideia que aparece em mais de um lugar

| Ideia | Lugares (linhas) | Vezes |
|---|---|---|
| "7 dias grátis, sem cartão" (ou "Começar/Testar 7 dias grátis") | botão do topo (939), menu do celular (952), botão do título (969), fim do teste ao vivo (1089 e 1090), calculadora (1164), como funciona (1200), intro dos planos (1320), lista dos planos (1427), FAQ "Posso testar…" (1522), chamada final (1586, 1589 e 1593); também `description`, `og:description` e `twitter:description` | 12 na página + 3 no cabeçalho |
| "Os 7 dias contam a partir do dia em que ela entra no ar" | 973, 1195, 1522 e 1590 | 4 |
| Se apresenta como assistente virtual ou atendimento automatizado | intro de recursos (1213), Segurança (1305 e 1306), FAQ 0-0 (1474) e FAQ do CFM (1574) | 5 |
| "Só o administrativo": não interpreta exame nem orienta tratamento | faixa (1011), intro de recursos (1213), "Lê fotos e PDFs" (1232), Segurança (1305), FAQ "Ela responde dúvidas médicas?" (1486) e FAQ do CFM (1574) | 6 |
| Passa para a equipe quando o paciente pede uma pessoa | topo (967), faixa (1009), Controle (1289), FAQ "E se ela responder algo errado" (1478), FAQ "Minha secretária…" (1490), FAQ "E quem prefere falar com uma pessoa?" (1494) e FAQ "Serve para dentista…" (1530) | 7 |
| A equipe assume qualquer conversa quando quiser | Controle (1288), FAQ 0-1 (1478) e FAQ 0-4 (1490) | 3 |
| A secretária não perde a função | Controle (1289) e FAQ "Minha secretária vai ficar sem função?" (1490), quase com as mesmas palavras | 2 |
| Responde 24 horas valores, convênios e horários | topo (967), faixa (1008), recurso (1217), plano (1336) e comparação (1404) | 5 |
| Lembrete com confirmar ou cancelar respondendo; horário volta a ficar livre | topo (967), problema (1127, a pesquisa), recurso (1219), plano (1339), comparação (1405) e FAQ 1-2 (1508) | 6 |
| Urgência vai para a equipe com a orientação cadastrada | recurso (1222), plano (1341) e FAQ 0-2 (1482) | 3 |
| Sem trocar de sistema; exporta para Google, Outlook e iPhone; importa por planilha | Controle (1291), plano (1337) e FAQ "Preciso trocar de sistema?" (1500) | 3 |
| Lista de números que ela não responde | Controle (1290) e FAQ "Divido o consultório…" (1534) | 2 |
| LGPD: a clínica é a controladora, a RXSync a operadora | faixa (1010), Segurança (1307) e FAQ "Quem é o dono dos dados?" (1566) | 3 |
| O trecho da conversa vai ao provedor de IA no exterior | Segurança (1308) e FAQ "Por onde os dados passam?" (1570), com as mesmas palavras | 2 |
| Resolução CFM 2.454 e as regras de cada conselho | Segurança (1306), FAQ "Serve para dentista…" (1530) e FAQ do CFM (1574) | 3 |
| Ajustes na hora, pelo painel | Para você (1247), lista dos planos (1431) e FAQ "Como faço ajustes…" (1526) | 3 |
| Formulário guiado de cerca de 10 minutos; "se preferir, preenchemos com você" | Como funciona (1189) e FAQ "Preciso entender de IA?" (1518); a Implantação completa (1419) diz o mesmo serviço com outras palavras | 3 |
| O que a Implantação completa inclui e quando é cobrada | a caixa dos planos (1417 a 1423) e a FAQ "O que é a Implantação completa?" (1540), **com quase o mesmo texto**; "Implantação completa opcional" nos dois cartões (1332 e 1358) | 4 |
| Teste aqui na página com 5 mensagens | Teste ao vivo (1023 e 1072) e FAQ "Posso testar…" (1522) | 3 |
| 5.000 mensagens por mês e cerca de 166 por dia | cartões (1346 e 1373), lista dos planos (1433) e FAQ "Como as mensagens são contadas?" (1552) | 4 |
| Cancelar com 30 dias de aviso, sem multa; 7 dias para desistir | lista dos planos (1428 e 1430), "Sem fidelidade" nos cartões (1332 e 1358) e FAQ "Como cancelo?" (1548) | 4 |
| Troca de plano pelo painel | lista dos planos (1429) e FAQ "Posso começar no Essencial…" (1556) | 2 |
| Assistente de gestão pede confirmação antes de agir | Para você (1248 e a conversa de 1269 a 1271), cartão do Gestão (1370) e comparação (1410) | 3 |
| Agenda por profissional e duração por tipo | recurso (1230), cartão (1366), comparação (1408) e FAQ 1-1 (1504) | 4 |
| Até 3 pessoas da equipe no painel | os 3 cartões (1344, 1371 e 1391) e a comparação (1407) | 4 |
| Pedir demonstração ou falar com uma pessoa | Como funciona (1201), fim do teste ao vivo (1091), Enterprise (1384) e chamada final com o formulário (1598) | 4 |
| Suporte das 9h às 18h | chamada final (1591) e resposta do formulário (1901) | 2 |

**Fora da página inicial:**
- a página do anúncio copia **palavra por palavra** 5 respostas das Dúvidas (`assistente-whatsapp-clinica/index.html`, linhas 82 a 86: "O paciente percebe…", "Ela responde dúvidas médicas?", "E quem prefere falar com uma pessoa?", "Preciso trocar de sistema?" e "Preciso entender de inteligência artificial?");
- se o texto mudar na página inicial, as duas páginas passam a dizer coisas diferentes; nenhum teste confere isso.

---

## 4. As 24 perguntas das Dúvidas

**Legenda:**
- **Objeção:** responde a uma dúvida que pode impedir a compra (confiança, risco, preço, trabalho para começar).
- **Detalhe:** explica como uma função funciona; caberia num guia, numa página de ajuda ou no painel.
- **Guia que responde:** um dos 6 guias publicados já trata do assunto, no texto ou nas perguntas dele.

| # | Aba | Pergunta (linha) | Tipo | Algum guia responde? |
|---|---|---|---|---|
| 1 | Atendimento | O paciente percebe que fala com uma assistente virtual? (1473) | Objeção (o paciente e a imagem da clínica) | Em parte: `ia-whatsapp-clinica-cfm` ("A IA precisa dizer que é IA?") |
| 2 | Atendimento | E se ela responder algo errado para um paciente? (1477) | Objeção (risco) | Não |
| 3 | Atendimento | O que ela faz quando chega uma urgência? (1481) | Objeção (risco) | Em parte: `mensagens-prontas-recepcao` (Situações delicadas) e `paciente-sem-resposta-whatsapp` (passar quando é urgente) |
| 4 | Atendimento | Ela responde dúvidas médicas? (1485) | Objeção (CFM e risco) | Sim, para a recepção: `paciente-sem-resposta-whatsapp` ("A recepção pode responder dúvida sobre sintoma…?") e `mensagens-prontas-recepcao` ("Como responder quando o paciente pede orientação médica"). Para a IA: `ia-whatsapp-clinica-cfm` (o que a IA não pode fazer) |
| 5 | Atendimento | Minha secretária vai ficar sem função? (1489) | Objeção (equipe) | Não |
| 6 | Atendimento | E quem prefere falar com uma pessoa? (1493) | Objeção (o paciente) | Sim: `ia-whatsapp-clinica-cfm` ("E se o paciente não quiser falar com a IA?") |
| 7 | Agenda | Preciso trocar de sistema? (1499) | Objeção (trabalho para começar) | Não |
| 8 | Agenda | Ela respeita tempos de consulta diferentes? (1503) | Detalhe | Não |
| 9 | Agenda | Ela envia lembrete de consulta? (1507) | Detalhe (já está em Recursos) | Sim: `reduzir-faltas-consultorio` ("Quando mandar o lembrete", "Como a RXSync faz") |
| 10 | Agenda | Consigo trazer os pacientes do sistema que uso hoje? (1511) | Objeção (trabalho para começar) para quem tem base; detalhe para os outros | Não |
| 11 | Começar | Preciso entender de inteligência artificial? (1517) | Objeção (trabalho para começar) | Não |
| 12 | Começar | Posso testar antes de colocar no WhatsApp da clínica? (1521) | Objeção (risco) | Não (os guias têm a chamada para o teste, sem explicar os 3 jeitos) |
| 13 | Começar | Como faço ajustes depois que ela estiver no ar? (1525) | Detalhe; objeção fraca (dependência) | Não |
| 14 | Começar | Serve para dentista, psicólogo, fisioterapeuta ou estética? (1529) | Objeção (público) | Não (nenhum guia por especialidade) |
| 15 | Começar | Divido o consultório com outros profissionais. Ela pode atender só o meu número? (1533) | Detalhe (caso específico) | Em parte: `whatsapp-pessoal-e-da-clinica` (separar o número) |
| 16 | Preço e contrato | O que é a Implantação completa? (1539) | Detalhe (repete a caixa dos planos, linhas 1417 a 1423) | Não |
| 17 | Preço e contrato | O que acontece no fim dos 7 dias? (1543) | Objeção (cobrança) | Não |
| 18 | Preço e contrato | Como cancelo? (1547) | Objeção (contrato) | Não |
| 19 | Preço e contrato | Como as mensagens são contadas? (1551) | Objeção (custo extra) | Não |
| 20 | Preço e contrato | Posso começar no Essencial e mudar depois? (1555) | Objeção fraca (escolha do plano); a resposta tem 3 palavras | Não |
| 21 | WhatsApp e dados | Posso perder o meu número? (1561) | Objeção (risco; dito por obrigação dos Termos 10.2, DEC-111) | Em parte: `whatsapp-pessoal-e-da-clinica` ("O WhatsApp da clínica com atendimento automático") |
| 22 | WhatsApp e dados | Quem é o dono dos dados dos pacientes? (1565) | Objeção (LGPD) | Em parte: `ia-whatsapp-clinica-cfm` ("E a LGPD") |
| 23 | WhatsApp e dados | Por onde os dados passam? (1569) | Objeção (LGPD) | Em parte: `ia-whatsapp-clinica-cfm` ("E a LGPD") |
| 24 | WhatsApp e dados | A assistente segue as regras do CFM? (1573) | Objeção (CFM) | Sim: `ia-whatsapp-clinica-cfm` (o guia inteiro) |

**A contagem:**
- 17 objeções, contando as "fracas" (13 e 20);
- 6 detalhes (8, 9, 13, 15, 16 e, em parte, 10);
- 4 perguntas com guia que responde por inteiro: 4, 6, 9 e 24;
- 6 com guia que responde em parte: 1, 3, 15, 21, 22 e 23.
- **As perguntas que já estão em outra seção da página** (seção 3): 4, 5, 6, 7, 9, 15, 16, 18, 19, 20, 22, 23 e 24.

---

## 5. O que já existe em páginas próprias

| Página | Indexada? | Segurança, LGPD e CFM | Planos | Integrações | Especialidades |
|---|---|---|---|---|---|
| **6 guias** (`/guias/`, DEC-172: `agendamento-pelo-whatsapp`, `ia-whatsapp-clinica-cfm`, `mensagens-prontas-recepcao`, `paciente-sem-resposta-whatsapp`, `reduzir-faltas-consultorio` e `whatsapp-pessoal-e-da-clinica`; todos de 28/10/2026) | sim (sitemap, FAQPage próprio) | **CFM:** o `ia-whatsapp-clinica-cfm` cobre a resolução (desde quando vale, o que pede, nível de risco, como ficar de acordo) e tem uma seção "E a LGPD". `whatsapp-pessoal-e-da-clinica` e `mensagens-prontas-recepcao` tratam das regras do CFM para a recepção e para o WhatsApp com o paciente. **Segurança técnica** (onde os dados ficam, criptografia, acesso): nenhum guia | nenhum (os guias não citam preço; a chamada é "teste grátis") | nenhum | nenhum (os exemplos são de clínica médica em geral) |
| **Página do anúncio** (`/assistente-whatsapp-clinica/`, DEC-191) | não (`noindex, follow`; fora do sitemap) | só as 5 perguntas copiadas (seção 3) | "A partir de R$ 299 por mês, depois do teste. Sem fidelidade no plano mensal." e "Ver os planos" (`/#planos`) | só "a agenda da RXSync … exportar … importar por planilha" | nenhuma |
| **Demonstração por link** (`/demo/clinica/#CODIGO`, DEC-125) | não (`noindex, nofollow`; só com o link que o Jean manda) | não é página de venda: mostra a assistente, o app e a central com a clínica do médico | não (o `verificar_site.mjs` proíbe preço e "R$" nela) | não | sim, por link: a clínica, o médico e a especialidade vêm do link (workflow 43) |
| **Termos v8 e Política** | a Política sim (sitemap); os Termos são abertos pelo link | o texto jurídico de tudo (LGPD, provedor de IA no exterior, 15 dias, risco do número) | o Anexo I lista o que cada plano inclui | Anexo I, itens 3 e 5 (sistema de gestão "em implantação"; sem Reservio) | não |
| **Teste ao vivo** (seção da própria página inicial) | — | — | — | — | **14 especialidades** no `<select>` (linhas 1042 a 1055), com valores e convênios de exemplo do workflow 40 |

**O que não tem página própria, contra os assuntos pedidos:**
- **Segurança e LGPD (técnica):** só a seção Segurança da página inicial e os Termos e a Política. O `docs/lgpd/promessas.md` diz o que pode ser afirmado (DEC-111).
- **CFM:** coberto pelo guia `ia-whatsapp-clinica-cfm`. A seção Segurança e a FAQ do CFM repetem o resumo.
- **Planos:** só a seção Planos da página inicial (a página do anúncio leva para ela).
- **Integrações (Reservio, link de agendamento do sistema, importar a agenda):** nenhuma página.
  - A página inicial cita o Reservio só numa linha do cartão Essencial (1338).
  - Nem a página inicial nem os guias citam o "Link de agendamento do seu sistema" (DEC-197) para quem usa iClinic, Doctoralia, Feegow ou Clinicorp.
- **Especialidades:** nenhuma página. Ficam só a FAQ "Serve para dentista…" (1529) e as 14 do teste ao vivo.
- **O Painel** (a seção nova que vai substituir "Para você"): nenhuma página própria.
  - A página inicial descreve o painel em "Para você" (linhas 1238 a 1278) e cita "Painel com resultados" no Essencial (1343).
  - Os nomes certos das telas estão no dicionário do `docs/mapa/painel-novo.md` (seção 2).
  - Todo caminho "X › Y" que a seção nova escrever é conferido pelo `verificar_site.mjs` contra a `caminhos_validos.json`.
