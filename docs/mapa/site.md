# Site (páginas e workflows 40 a 43)

[← Mapa](README.md)

O site público (repositório `rxsync`, GitHub Pages, domínio do `CNAME`): cada página, o que ela chama no n8n, e os
workflows que atendem só o site. O painel da clínica (`/painel/`, DEC-156) tem página própria: [painel-novo.md](painel-novo.md); o `autoedicao.html` só leva para lá, com o mesmo `?t=` e o mesmo `#` ([painel.md](painel.md)).

## Páginas

```mermaid
flowchart LR
  IDX[index.html] -->|mini teste| W40[40]
  IDX -->|formulário| W41[41]
  AVX([avxautomacao.com.br:<br/>formulário da AVX]) -->|formulário AVX| W41
  IDX -->|Contratar| CON[contratar.html]
  CON -->|cadastro| W20[20]
  CON -->|cobrança e link| W30[30]
  CON -.->|termos v7| TER[termos/]
  E1([e-mail do 21]) --> ONB[onboarding.html] -->|abrir e salvar| W22[22]
  E2([e-mail do 22]) --> CNT[conectar.html] -->|QR, estado, testar| W23[23]
  E3([e-mail do 23]) --> TST[teste.html] -->|chat de teste| CW[Chatwoot] --> W10[10]
  E4([e-mail do 23]) --> PAI[autoedicao.html<br/>passagem] --> PN[painel/<br/>painel da clínica] --> PM[painel-novo.md]
  PN -->|entrar, senha, sair| W29[29]
  PN -->|agenda, pacientes, ajustes| W24[24, 12, 13, 23, 32]
  E5([e-mail do 29: exclusão]) --> EXC[conta-excluir.html] -->|ver, confirmar| W29
  E6([link #CODIGO do Jean]) --> DEM[demo/clinica/<br/>entrada, app, central,<br/>escopo, manual] -->|abrir, eventos, escopo, conversar| W43[43]
```

| Página | Origem | Destino | O que passa |
|---|---|---|---|
| `index.html` | visitante | 40 (`/mini-teste-iniciar`, `/mini-teste-mensagem`) | Seção "Teste a assistente agora": especialidade, clínica, profissionais, WhatsApp e até 5 mensagens. |
| `index.html` | visitante | 41 (`/formulario-site`) | Seção de contato: pedido de demonstração (fica 180 dias em `pedidos_demonstracao`; Vendas no Telegram recebe só "Novo pedido, veja na Central"). |
| `index.html` do **avxautomacao** (outra empresa, DEC-128) | visitante do site da AVX | 41 (`/formulario-avx`) | Formulário de contato da AVX: nome, e-mail, telefone (opcional), tipo de projeto, UF, cidade e mensagem (até 3.000 letras), com o cabeçalho `x-avx-origem: avx-site-2026` e o campo escondido `website`. Vai só ao Telegram (categoria avx), **com os dados**; nada no banco nem na Central. O `verificar_site.mjs` do `avxautomacao` confere o endereço e o cabeçalho. |
| `index.html` | visitante | `contratar.html?plano=...&ciclo=...&origem=...` | Botões dos planos e os "Testar 7 dias grátis". Enterprise abre o formulário ("Falar com a equipe"). Desde o `sql/073` (S15 da #203), o botão leva a origem do clique (`data-origem`: topo, hero, mini_teste, planos…) e o contratar a manda no cadastro (`origem_clique`, gravada pelo 20), para a Central contar os testes por origem (Análise › Crescimento, 90 dias). |
| `contratar.html` | visitante | 20 (`/cadastro`) | Molde F desde a entrega 4 do novo front (DEC-156): Plano › Quem vamos atender › Faturamento › Termos › Confira suas respostas › concluído. Ao passar do passo 2 (Quem vamos atender): o lead (a checagem do e-mail saiu, DEC-101). No passo 1, desde a auditoria de 01/11/2026: a caixa desmarcada "Quero a Implantação completa" (DEC-182), que muda o preço mostrado. No Confira suas respostas: a linha da Implantação completa (com "Alterar"), o aceite dos Termos (v8) e do Anexo II, o aceite opcional dos e-mails de novidades (DEC-183) e o envio, com `modalidade` teste (botão "7 dias grátis") ou contratado. Depois do "Pagar agora", "Pagamento confirmado" na própria página (#225, item 15). |
| `contratar.html?ref=PX-XXXXX` | lead da prospecção | 52 (`/prospeccao-clique`), 20 | Com um código válido: avisa o clique (uma vez, falha ignorada enquanto o 52 está desligado) e o cadastro leva `_origem: "prospeccao PX-XXXXX"` no lugar do `document.referrer`. Desde a DEC-111, o código fica guardado na aba (`sessionStorage`, `rx_ref`, só o código) e vai junto no "Voltar aos planos" (`/?ref=…#precos`); a página inicial guarda o mesmo código e o acrescenta a todos os links para o `contratar.html`, para a origem não se perder na volta. Desde o `rxsync` #78 (PR A da #191, N-36), o código **não vai ao Google Analytics**: o `consentimento.js` tira o `ref` do endereço da página e do da página anterior (o `plano` e o `ciclo` continuam). A Política v19 (PR C) declara o clique e o `rx_ref`. Ver [marketing](marketing.md). |
| `contratar.html` | visitante | BrasilAPI | Busca o endereço pelo CEP e a razão social pelo CNPJ. |
| `contratar.html` | visitante | `termos/2026-10-v7.html` | Os termos aparecem num quadro, já preenchidos com os dados digitados (pela própria página, dentro do quadro). A versão que a pessoa viu (`2026-10-v7` desde o PR C da #191; antes, a v6) vai no aceite; o 20 grava pela regra do contrato novo do banco (`aceitas_contrato`, DEC-150): depois da troca, a v6 de uma página antiga aberta recebe "Os Termos mudaram. Recarregue a página". |
| `contratar.html` | visitante | 30 (`/cobrar-agora`, `/link-pagamento`) | Só na contratação paga: pede a cobrança na hora e pergunta pelo link do Asaas a cada 3 s, por até ~90 s, para mostrar "Pagar agora". |
| `onboarding.html` | clínica (link do e-mail do 21) | 22 (`/onboarding`) | Molde F desde a entrega 4 (DEC-156): 6 etapas (as listas no modelo escrever › Adicionar desde o PR 5 da #225) e a 7ª, Confira suas respostas, com a aprovação do responsável técnico e o envio. A tela final tem "Conectar o WhatsApp agora" e "Ir ao painel e criar a senha" (no painel, o botão "Criar senha"). `abrir` e `salvar` com o `token_onboarding` do endereço (`?t=`). O Google Analytics recebe o endereço sem o token. |
| `conectar.html` | clínica (link do e-mail do 22, que vale 7 dias, só antes do go-live) | 23 (`/conectar`) | `status`, `qr` (mostra o QR até conectar, só com o WhatsApp desconectado) e `testar` (ambiente de teste), com o `token_conexao`. Link vencido: "Este link venceu" (DEC-094). Depois do go-live, o link só diz "conectado"; o código sai pelo "Reconectar" dentro do painel (DEC-097). |
| `teste.html` | clínica (link do e-mail do 23) | Chatwoot → 10 | Abre o chat do Chatwoot com o `website_token` da caixa de teste (`?token=`); a conversa cai no workflow 10 como uma mensagem de paciente. |
| `painel/` (desde a entrega 3 do novo front, DEC-156) e `autoedicao.html` (só a passagem para `painel/`, com o mesmo `?t=` e `#`) | clínica ("Entrar no painel" nos e-mails do 23, do 24, do 31 e da Central, que levam ao `rxsync.com.br/painel/` desde o `sql/065`, S14; na transição, o link antigo `?t=`) | 29, 24, 13, 12, 23, 32 | O painel. Entrada com e-mail, senha e código no e-mail (29, DEC-097); a sessão vai no cabeçalho `x-rxsync-painel`. No navegador ficam só a sessão (`sessionStorage`, `painel_sessao`) e, com "Lembrar este aparelho", a lembrança (`localStorage`, `painel_lembranca`); o `verificar_site.mjs` confere. Testes: os 11 `scripts/painel_*.mjs` (além do `painel_montar.mjs`, que monta a página) (entre eles `painel_entrada.mjs` e `painel_importar_agenda.mjs`, Agenda › Ajustes da agenda › Integração e planilhas › Importar a agenda de outro sistema, DEC-093), no Chrome e no motor do Safari. Os recursos do Gestão valem pelo `recursos` que o 24 manda (DEC-063). Ver [painel.md](painel.md). |
| `conta-excluir.html` (DEC-114, no ar desde o PR do site depois do `sql/051`) | dono (link do e-mail "Confirme o cancelamento e a exclusão da conta", que vale 24 horas) | 29 (`/painel-entrada`) | O link vem depois do `#` (não vai ao servidor do site nem a lugar nenhum além do 29). `conta_exclusao_ver` ao abrir (só mostra o que vai acontecer); `conta_exclusao_confirmar` no botão. `noindex`, sem Google Analytics nem chat. |
| `guias/` (DEC-172; instalada em 28/10/2026, sem texto) | visitante (Google, link) | `contratar.html?…&origem=guia_<endereço>` | Os guias do site: uma página por guia (`guias/<endereço>/`) e, com pelo menos um guia publicado, a página Guias (`guias/`). Nada chama o n8n; sem Google Analytics, sem chat e sem JavaScript. A chamada e o cartão "Teste na sua clínica" levam ao contratar com a origem do clique (`data-origem="guia-<endereço>"`; no endereço, `guia_<endereço com _>`, até 30 letras, o que o cadastro aceita, S15). Com os PRs do lote 1 (28/10/2026), 6 guias publicados (lista e situação em `docs/front/guias.md`); o guia de exemplo saiu com o primeiro. Ver "Guias" abaixo. |
| `404.html` (DEC-156, entrega 4) | quem abre um endereço que não existe | — | A página "não encontrada" do GitHub Pages, no visual do Âncora, com "Ir para a página inicial" e "Entrar no painel da clínica". Nada roda. |
| `privacidade.html`, `termos/2026-10-v1..v7.html` | — | — | Estáticas. Desde o PR C da #191: Política v19 e Termos v7 (DEC-151: sem promessa de backup diário nem de atualização periódica, a Cláusula 6.5 diz que não há rotina de backup e que o Cliente será avisado se passar a haver; sai também o "ambiente de produção separado do de testes" do Anexo II, item 7; Resend no Anexo II; o clique e o `rx_ref` da prospecção; "menor privilégio" e bases transitórias como são hoje). Antes: Política na versão 2026-10-v18, publicada em 22/10/2026 e vigente em 23/10/2026 (DEC-143 e DEC-144: prospecção só na saúde, pausa e acessos do painel, demonstração sob medida, IA da Central, Telegram sem dados de pacientes salvo o aviso de urgência que não chega, fornecedores, prazos novos, fim do contrato, e as promessas sem prova fora; a v17, DEC-125: a demonstração por link, seções 3, 3.2, 6, 8 e 9; a v16, DEC-117: fontes no próprio site e a equipe no painel; a v15, DEC-113: o Google Analytics só com o aceite do aviso de cookies e o chat só no toque, seções 3 e 9; a v14, DEC-093: a importação da agenda, seções 4.1 e 8, que estava num ramo antigo e entrou no Lote C; a v13, da DEC-097: entrada do painel com e-mail, senha e código, o armazenamento no aparelho e a análise das conversas da prospecção por IA, seções 3, 3.1, 6, 8, 9 e 10; a v12 trouxe o Asaas da clínica, DEC-092; a v11, o link de pagamento, DEC-091; a v10, a prospecção, DEC-083). Termos em uso: v6 (DEC-113: a equipe responde pelo mesmo número, Cláusula 10.3 e Anexo IV; importação de pacientes disponível, Anexo I; dois fatores como são hoje, Anexo II, item 7), que vale na hora para novas contratações e, para quem já é cliente, em 20/11/2026 ou antes, no aceite pela tela "Termos atualizados" do painel, na criação da senha ou ao conectar o Asaas (`aceites_documentos`); as anteriores (v1 a v5) ficam para quem aceitou antes. |
| `demo/clinica/` (DEC-125, `rxsync` #69) | médico ou clínica (link `#CODIGO` que o Jean manda pelo WhatsApp dele) | 43 (`/demonstracao`) | Demonstração por link: entrada (`index.html`), app do paciente (`app/`, itens 1 a 38), central do médico (`central/`, itens 39 a 46), escopo (`escopo/`, os itens de `escopo/itens.js`, iguais aos da Central; 51 desde o `rxsync` #73) e manual (`manual/`, itens 47 a 51). O código vem depois do `#` e vai no corpo de cada pedido; a página recebe só clínica, Dr./Dra., médico, especialidade, cidade, cor e o escopo marcado. Uso em lotes a cada 10 s e no `sendBeacon` ao sair; aviso de privacidade no 1º acesso (desde a DEC-191, no celular uma faixa de 2 linhas no rodapé que reserva o espaço, e o tutorial espera o "Entendi"; no iPad e no computador, o celular tem 430 px com a barra de baixo fora da rolagem e, a 1024 px, "O que o paciente faz aqui" ao lado, com 3 passos do Manual). Desde o `rxsync` #72, sem "Quero conversar" (o 43 continua aceitando o tipo `conversar`, mas a página não manda mais). Sem código: o convite ("Pedir uma demonstração" leva a `/#contato`); inativo, muitas tentativas e fora do ar (`indisponivel`) têm tela própria. `noindex`, fora do `sitemap.xml`, sem Google Analytics nem chat. O `verificar_site.mjs` acusa preço, prazo em semanas, dias úteis, nomes da outra demonstração e WhatsApp ou telefone na pasta; o `scripts/demo_clinica_telas.mjs` confere no celular (360 a 430 px), no iPad e no computador, no tema claro e no escuro (`TEMA=escuro`) e em qualquer das 6 cores (`COR=…`). Visual (`rxsync` #71): sistema próprio em `comum/demo.css` (tokens, a cor da clínica em escala de 50 a 900, tema escuro que segue o aparelho com troca manual, vidro só na navegação); o app tem 4 abas (Hoje, Registrar, Aplicações, Evolução) e o perfil no canto, e os registros abrem em folhas; a central começa pela triagem, com lista e ficha lado a lado no iPad e no computador; o escopo tem grupos dobráveis e a barra fixa com o resumo. Na entrada, no iPad e no computador, o app roda num celular na tela (`app/#CODIGO&embed=1`): usa os dados que a entrada já recebeu (sem outro `abrir`) e só registra uso depois que a pessoa mexe nele. Ficam só na aba (`sessionStorage`, nada vai ao servidor): o tema (`demo_tema`), as partes já vistas (`demo_visto`, o "Você já viu 1 de 3") e o interruptor "Mostrar itens do escopo" (`demo_itens`). Produto × demonstração (`rxsync` #72): o app e a central são o produto, sem marcas de demonstração; a única parte "da demonstração" é a faixa no topo (branca desde a DEC-191; antes escura) ("Demonstração · clínica", Início · App · Central · Escopo e o interruptor "Mostrar itens do escopo", desligado por padrão); o escopo é uma proposta, com cara de documento. App e central rodam na mesma página (`comum/produto.js`) e leem uma fonte só de dados de mentira (`comum/dados.js`, datas relativas ao dia em que a página abre): o que muda num aparece no outro sem guardar nada no aparelho. A matriz dos dados está em [demonstracao-dados.md](demonstracao-dados.md). Manual, fluxogramas e tutorial (DEC-126, `rxsync` #73): `comum/manual.js` é o mapa completo (cada tela do app e da central: o que é, para quem, o passo a passo, de onde vêm os dados, o outro lado, o porquê, os elementos e os estados; as regras; os fluxos; os passos do tutorial). Dele saem a página `manual/` (ao lado do escopo, na faixa: Início · App · Central · Escopo · Manual; dois manuais com busca, sumário e "Ver na tela", e os fluxogramas em SVG de `comum/fluxos.js`), o tutorial de primeiro acesso (`comum/tutorial.js`: balões no app e na central, "?" no topo para ver de novo, "já viu" só na memória da página) e as respostas de uso do assistente do app. O registro de uso do manual vai como `pagina: escopo`, telas `manual-*` (o 43 só aceita entrada, app, central e escopo; nada muda no servidor). O `demo_clinica_telas.mjs` confere que cada tela do manual, cada etapa dos fluxos e cada item do escopo apontam para uma tela que existe, e percorre o tutorial inteiro. IA do paciente, IA da central e consumo de IA (DEC-127, `rxsync` #74): IA simulada em `comum/ia.js` (sem serviço), com o personal no app e no WhatsApp simulado (consentimento e SAIR), o assistente da central com ações só depois do "Confirmar", o Registro da IA e o consumo em créditos (itens 52 a 57). Cada página carrega só o seu produto; o outro vem na troca pela faixa. |
| `central/` | Jean | 04 (`/central`) | Central RXSync, o painel do administrador: uma página só (`central/index.html`), com as fontes do próprio site (Inter, `assets/fontes/`; a pasta `central/fontes/` saiu na entrega 5), as cores do `assets/ancora/tokens.css`, o `manifest.webmanifest` branco (Tela de Início do iPad) e nenhum script de terceiros nem Google Analytics; a regra de segurança (`<meta>`) é conferida por `scripts/central_csp.mjs`. Entrada: e-mail + senha + código no Telegram particular (DEC-062, publicada). Seções (DEC-068): Hoje, Clientes, Financeiro e Saúde do sistema (Operação); Crescimento, Métricas, Uso e limites, Avisos e Agregados (Análise); Prospecção e Demonstrações (Marketing); Segurança, API (Enterprise) e Ajustes da Central (Administração); e o assistente da Central. Os nomes antigos (Início, Dinheiro, Funil, Sessões, Chaves) saíram. A aba Clientes completa (fase 4, DEC-063 a DEC-065, PR #43) está publicada: cada bloco da ficha só aparece com a sua chave ligada, e os dados sensíveis (CPF, CNPJ, faturamento, aceite) ficam numa tela à parte (`#sensivel/...`), nunca no armazenamento do navegador. Redesenho aprovado (DEC-068): seções, navegação e sistema de design em [central-design.md](central-design.md); a página está no ar, montada de `central/fonte/` pelo `central_montar.mjs`, no visual claro desde a entrega 5 do novo front (DEC-156). Ver [central.md](central.md). |
| `index.html`, `contratar.html`, `onboarding.html`, `conectar.html` | visitante | Chatwoot | Chat de suporte da própria RXSync (widget do Chatwoot). Desde a DEC-112, o widget não carrega sozinho: um botão leve (`assets/consentimento.js`) carrega o chat só quando a pessoa toca nele ou quando abre o link de suporte (`?suporte=1`). Desde o `rxsync` #79 (DEC-152), no `contratar.html`, no `onboarding.html` e no `conectar.html` (`data-chat-fora` na tag do `consentimento.js`), o botão abre o chat numa aba nova, na página inicial (`/?suporte=1`): o widget do Chatwoot põe `<style>` e `style=` na página, e só o `index.html` e o `teste.html` têm estilos livres na regra de segurança. Os estilos do aviso de cookies e do botão ficam em `assets/css/consentimento.css`. |
| `index.html`, `contratar.html`, `onboarding.html` | visitante | Google Analytics | Visitas e eventos: na página inicial, `click_cta`, `iniciar_teste`, `click_cta_plano`, `trocar_ciclo`, `click_cta_form`, `abrir_chat_demo`, `generate_lead` (só o formulário), `usar_calculadora`, `scroll_depth` e os `mini_teste_*`; no `contratar.html`, `begin_checkout`, `checkout_etapa_*`, `sign_up` (a conversão principal do Google Ads, DEC-191), `purchase`, `link_pagamento_exibido` e `pagamento_confirmado_na_pagina`. O `scroll_depth` mede outra página desde a revisão de texto de 03/11/2026 (DEC-198: a página ficou cerca de 6% mais baixa no celular). Desde a DEC-112, só depois de "Aceitar" no aviso de cookies (`assets/consentimento.js`, escolha em `localStorage`, `rx_cookies`); antes disso, ou com "Só os necessários", o script do Google não carrega e os eventos são descartados. "Preferências de cookies" no rodapé reabre o aviso. Desde a DEC-191: **Consent Mode básico** (`consent default` negado; o "Aceitar" libera só `analytics_storage`, `ad_storage` e `ad_user_data`, antes do `config`; `ad_personalization` sempre negado, sem remarketing); o aviso de cookies cita o Google Analytics e o Google Ads (medir as visitas e os anúncios); Política v21 (Google Ads só para medir os anúncios); os eventos recomendados junto dos de sempre (`begin_checkout` ao sair do passo 1 do contratar, `sign_up` no teste criado, a conversão principal do Google Ads, `purchase` no pagamento confirmado na página, com o código da contratação, e `generate_lead` só no formulário; o mini teste ficou só com `mini_teste_inicio`); o gclid e as UTMs de chegada ficam na aba (`rx_chegada`) e vão na primeira página vista depois do "Aceitar"; a origem curta (`rx_origem_campanha`, "fonte / meio / campanha" ou "google / cpc") vai ao 20 na contratação (`origem_campanha`, DEC-190). Teste: `scripts/anuncio_analytics.mjs`. "Preferências de cookies" (`data-cookies`, aberto pelo `consentimento.js`) no rodapé das cinco páginas com Google Analytics: a inicial, a do painel, a do anúncio, o `contratar.html` (um rodapé só com o botão) e o `onboarding.html` (ao lado da Política), conferido pelo `verificar_site.mjs` (DEC-200). |
| `assistente-whatsapp-clinica/` (DEC-191) | quem chega pelo anúncio | `contratar.html?…&origem=anuncio` | A página do anúncio: título "Secretária virtual no WhatsApp para clínicas", uma chamada só ("Testar 7 dias grátis, sem cartão"), 3 provas, as Dúvidas, "Ver os planos" e "Converse com ela agora" (o teste ao vivo da página inicial). `noindex`, fora do `sitemap.xml` (o `verificar_site.mjs` confere), canônica na página inicial, Google Analytics só com o "Aceitar" e o chat numa aba nova. O arquivo de verificação do Search Console (`google….html`, propriedade "Prefixo do URL") fica na raiz; o `verificar_site.mjs` aceita só a linha do Google e trava quando uma página do sitemap muda sem o `lastmod` (DEC-210; antes só avisava). |
| `painel-da-clinica/` (DEC-199, DEC-200) | quem está decidindo | `contratar.html?…&origem=painel_pagina_topo` e `painel_pagina_final`; `/#planos`; `/#contato` | A página do painel: abertura ("A agenda, os pacientes e a assistente da clínica, num lugar só.", a Hoje no celular e, do iPad em diante, a Agenda ao lado), o assistente de gestão (chat em texto que se escreve sozinho, com o toque em "Confirmar", o cartão "O que mudou" e o resumo da agenda no WhatsApp; para com "reduzir movimento"), um dia na clínica, a clínica inteira, a tabela dos planos (sem preço) e a chamada final. Os prints vêm do próprio painel (`scripts/painel_prints.mjs`, a "Clínica Exemplo" inventada: nomes abreviados, e-mails `@clinica.exemplo`, telefones mascarados), em WebP 1x e 2x, carregados sob demanda; o `verificar_site.mjs` confere os arquivos, o texto alternativo e o tamanho, e avisa quando o painel mudou depois dos prints (`prints.json`). Indexada, no `sitemap.xml`. Desde a DEC-200: o topo e o rodapé do site são os dos guias, montados pelo `scripts/guias_montar.mjs` a partir do `guias/_fonte/molde.html` (entre as marcas "topo do site" e "rodapé do site"; o "Começar grátis" do topo com a origem `painel_pagina_menu`; o rodapé com "Preferências de cookies"), o `guias.css`, os dados estruturados (Organization, WebPage e o caminho Início › Painel da clínica, sem FAQ) e o `scroll_depth` (25, 50, 75 e 90%, só depois do "Aceitar"). Links: o rodapé e o menu do celular da página inicial, o rodapé e o menu do celular dos guias e da página Guias (no computador não cabe: 1.078 px em 1024 e 1.215 px no topo de 1.160 px em 1280). A seção da página inicial vem depois. |
| `index.html` | visitante | — | Desde a DEC-111: só promessas com prova (convite do Google para todos, DEC-026; ajustes como no Anexo I dos Termos; risco de bloqueio do WhatsApp como nos Termos 10.2, sem oferecer a API oficial; segurança só com o que o `docs/lgpd/promessas.md` comprova; números da Meta e do BMJ fiéis às fontes, sem o "7x"); rodapé com razão social, CNPJ, e-mail e "Florianópolis/SC", sem rua nem número (decisão do Jean; ver ponto de atenção 7). |

Todas as chamadas ao n8n mandam o cabeçalho `x-rxsync-origem: rxsync-site-2026` (o `/cobrar-agora` também, desde a #71). Em todo pull
request do site, o GitHub roda `scripts/verificar_site.mjs` (links internos, JSON, todas as páginas no mesmo n8n, nada de
`localhost`, a CSP de cada página, a identidade e as regras da P12 do painel e da Central; ver "Visual e identidade") e os
testes de tela no Chrome (e os do painel também no motor do Safari). Com a DEC-117 (PR do site depois do `sql/051`): título, descrição e dados estruturados novos, `sitemap.xml`
com as páginas públicas, `noindex` em `conectar.html` e `conta-excluir.html`, a meta do Search Console comentada até o
Jean ter o código, e as fontes (Figtree e Inter) servidas do próprio site, sem o Google Fonts (nos Termos v1 a v6 só o
`<head>` muda). Também estão no site: `robots.txt` (desde a DEC-210, cada robô de busca e de treino pelo nome, liberado; o Bytespider barrado; as páginas de uso, `/painel/`, `/central/`, `/demo/`, `autoedicao.html`, `onboarding.html`, `conectar.html`, `contratar.html`, `conta-excluir.html` e `teste.html`, fora para todos; o `verificar_site.mjs` confere e trava o `llms.txt`), `sitemap.xml` (a página inicial, a página do painel, a política, a página Guias e os guias publicados, que entram pelo `guias_montar.mjs`, DEC-172; o `lastmod` conferido a cada PR, DEC-210), os municípios por UF
(`assets/municipios/`, usados no painel em Feriados) e a pasta `demo/` (projeto Enterprise, não detalhada).

## Workflows do site

| Nº | Workflow | Dispara | Lê | Grava | Chama | Serviços externos |
|---|---|---|---|---|---|---|
| 40 | Site - Mini teste | webhooks `POST /mini-teste-iniciar` e `POST /mini-teste-mensagem` (`index.html`) | `mini_teste`, `avisos_internos_dia` | `mini_teste`, `avisos_internos_dia` | 02 | OpenAI |
| 41 | Site - E-mail e formulário | webhooks `POST /email-recebido` (Resend), `POST /formulario-site` (`index.html`) e `POST /formulario-avx` (site da AVX, DEC-128) | `config_segredos` (pela função da assinatura) | `pedidos_demonstracao` (`rx_central_pedido_gravar`) | 02 | Resend |
| 42 | Site - Datalog da demo | — | — | — | — | — |
| 43 | Site - Demonstração por link | webhook `POST /demonstracao` (`demo/clinica/`) | `demonstracoes`, `demonstracao_visitas`, `estado_workflows` (`43_codigo`), `central_config` (`demo_links`) | `demonstracoes`, `demonstracao_visitas`, `demonstracao_eventos`, `demonstracao_escopo`, `demonstracao_envios`, `estado_workflows` (`rx_demonstracao_site`) | 02 | — |

O 42 existe só por causa de um projeto Enterprise e não é detalhado (ver Pontos de atenção).

## 40: mini teste da assistente

```mermaid
flowchart LR
  IDX([index.html:<br/>Teste a assistente]) -->|iniciar| I[Validar e<br/>conferir limites]
  I --> MT[(mini_teste)]
  I -->|teto do dia| AD[(avisos_internos_dia)]
  IDX -->|mensagem| M[Gastar 1 de 5<br/>mensagens]
  M --> IA[OpenAI]
  IA --> MT
  I & M --> TG[02 Vendas e Alertas]
```

| Origem | Destino | O que passa |
|---|---|---|
| `index.html` | 40 (`/mini-teste-iniciar`) | Especialidade (modelo pronto: serviços, valores e convênios de exemplo), nome da clínica, até 3 profissionais, WhatsApp, página de origem. Precisa do cabeçalho `x-rxsync-origem`, que só filtra robôs simples (está no código público; W-07): a proteção são os limites no banco. |
| 40 | `mini_teste` | Cria o teste com uma agenda de exemplo, que fica só no servidor, para a IA (desde a DEC-204, a resposta ao site leva só a sessão, a clínica e a especialidade; `rx_mini_teste_criar`, desde o `sql/059`: os limites conferidos com uma trava, W-06). Limites: 3 testes por WhatsApp e 8 por IP em 24 h, 300 no total por dia. Apaga testes com mais de 90 dias. |
| 40 | `avisos_internos_dia` e 02 | Bateu o teto de 300: aviso em Alertas, uma vez por dia. Teste começou e terminou: só a especialidade, a origem e se agendou, em Vendas; a clínica, o WhatsApp e a conversa ficam na Central › Crescimento (desde o `sql/059`, DEC-134). |
| `index.html` | 40 (`/mini-teste-mensagem`) | Código da sessão e a mensagem. Reserva 1 das 5 mensagens (teste de até 6 horas, uma mensagem por vez) e, desde o `sql/059`, 1 das 8 chamadas à IA do teste (`rx_mini_teste_reservar`; W-01, DEC-135). |
| 40 | OpenAI → `mini_teste` | A IA responde e, se marcar, devolve o agendamento; desde a DEC-204 o site não tem mais a agenda de exemplo e só conta o agendamento para a medição (a consulta aparece na resposta da assistente). Falhou: devolve a mensagem gasta (a chamada continua contando: com 8, o teste para). Na 5ª mensagem, o aviso (sem dados) vai para Vendas. |

## 41: e-mail recebido e formulário do site

```mermaid
flowchart LR
  RS([Resend: e-mail chegou]) -->|/email-recebido| F[Só as caixas<br/>da RXSync]
  F --> B[Buscar o e-mail<br/>completo no Resend]
  B --> SUP[02 Suporte<br/>só o aviso e o domínio]
  IDX([index.html:<br/>formulário]) -->|/formulario-site| P[Montar pedido<br/>de demonstração]
  P --> VEN[02 Vendas<br/>só o aviso, sem dados]
  VEN --> PD[(pedidos_demonstracao<br/>180 dias)]
  PD -. não gravou .-> VEN2[02 Vendas<br/>pedido não guardado]
  AVX([avxautomacao.com.br:<br/>formulário]) -->|/formulario-avx| M[Montar contato AVX]
  M -->|válido| BAVX[02 AVX<br/>com os dados]
  M -->|campo escondido| OK[ok, sem aviso]
  M -->|inválido| REC[recusa com<br/>a mensagem]
```

| Origem | Destino | O que passa |
|---|---|---|
| Resend | 41 (`/email-recebido`) | Aviso de e-mail recebido. Desde o PR 1 de 22/10/2026 (DEC-138): o Webhook responde 200 na hora (sempre) e guarda o corpo cru; a assinatura svix é conferida no banco (`rx_resend_assinatura`; modo em `config_segredos`, que fica em observar: a recusa foi abandonada, DEC-160), com a contagem do dia em `estado_workflows` (`41_assinatura`) e um aviso por dia em Alertas. Desde o `sql/070` (S16 da #203), o motivo `sem_segredo` (o segredo nunca colado) só entra na contagem, sem aviso. Segue só se o destinatário for uma das duas caixas da RXSync e vier o `email_id`. |
| 41 | Resend → 02 | Busca o e-mail no Resend (confirma o remetente) e manda para Suporte só "📧 Chegou e-mail de alguém @dominio", com só o domínio de quem mandou: sem o endereço, o nome, o assunto e o texto, que podem ser ou citar paciente (N-34, DEC-154). O e-mail inteiro se lê no Resend (Emails › Received). |
| `index.html` | 41 (`/formulario-site`) | Pedido de demonstração (plano escolhido, contato). Recusado sem o cabeçalho do site, que só filtra robôs simples (W-07); a proteção é o limite de 30 por hora no banco. |
| 41 | 02 | Só "📋 Novo pedido de demonstração, veja na Central › Crescimento" (era o "Funil" da Central até o PR B de 27/10/2026, S8), em Vendas: sem nome, clínica, e-mail, WhatsApp nem `wa.me` (DEC-061). |
| 41 | banco | Desde o `sql/059` (W-04, DEC-135): antes do aviso, `rx_central_pedido_conferir` confere o limite de 30 pedidos por hora. Fora dele: o pedido não é gravado e o "não foi guardado" sai no máximo uma vez por hora; banco fora: avisa do mesmo jeito. |
| 41 | `pedidos_demonstracao` | **Depois** do Telegram, com "continuar se falhar": nome, clínica, e-mail, WhatsApp (só dígitos), sistema e plano. No máximo 30 por hora. Apagado em 180 dias pelo 03 (Política v9, seção 8; DEC-053). Aparece na Central (Crescimento, bloco Pedidos). |
| 41 | 02 | Se a gravação falhou (banco fora) ou o limite já estava cheio: "⚠️ … não foi guardado", sem dados (o do limite, no máximo uma vez por hora). |
| 41 | execuções do n8n | O 41 não guarda execuções que dão certo (DEC-061); os pedidos e e-mails não ficam mais nelas. |
| site da AVX | 41 (`/formulario-avx`, só `avxautomacao.com.br` e `www.`) | Contato da AVX (DEC-128). Sem o cabeçalho `x-avx-origem: avx-site-2026`: "Requisição não reconhecida.". Com o campo escondido `website` preenchido (robô): responde `ok` e não avisa. Recusa com a mensagem em português (o site mostra): nome vazio, e-mail inválido, telefone preenchido com menos de 10 ou mais de 13 dígitos, mensagem vazia. Corta nome (120), e-mail (160), cidade (80) e mensagem (3.000, com "… (cortado)"); UF só da lista das 27; tipo de projeto pela lista do site (outro valor vira "Outro"). |
| 41 | 02 (categoria `avx`) | "🔴 AVX · Novo contato pelo site", com nome, e-mail, telefone (só dígitos), cidade/UF, assunto e mensagem. Exceção à DEC-061 (DEC-128). No 02, vai pelo **Bot AVX** (HTML, com `&`, `<` e `>` escapados; sem `parse_mode` o n8n manda em Markdown e um `*` ou `_` do visitante quebraria o aviso) e, se falhar, pelo **Bot reserva (AVX)**; nenhum dos dois passa pela Central (`central_avisos`). Nenhum nó de banco nesse caminho; o `verificar.mjs` confere. |

## 43: demonstração por link

Uma demonstração genérica do app e da central, com o nome e a cor da clínica, aberta por um link criado na Central ›
Demonstrações (DEC-125). Separada da demonstração do Dr. André (42). A página `demo/clinica/` está no `rxsync` #69
(a demonstração e a Política v17); com a chave `demo_links` desligada, o 43 responde "não está mais ativo" a qualquer link.

```mermaid
flowchart LR
  PG([demo/clinica/#CODIGO]) -->|abrir, eventos,<br/>escopo, conversar| L[Ler pedido:<br/>origem, formato,<br/>código, 64 mil letras]
  L -->|recusado| R1[Responder recusa]
  L --> DB[rx_demonstracao_site]
  DB --> D[(demonstracoes<br/>e o uso)]
  DB --> R[Responder]
  R -->|avisar| TG[02 Vendas:<br/>clínica e DEM-N]
  DB -. banco fora .-> IND[Responder indisponível]
  IND --> LIM["Limitar alerta (banco):<br/>1 por hora"]
  LIM --> E01[01 Alerta de erro]
```

| Origem | Destino | O que passa |
|---|---|---|
| `demo/clinica/` | 43 (`/demonstracao`) | `tipo` (abrir, eventos, escopo, conversar), o código do link (16 letras, depois do `#`), códigos aleatórios do aparelho e da aba e o resto do tipo. Aceita o cabeçalho `x-rxsync-origem` ou a origem `https://rxsync.com.br` (o envio ao sair da página, `sendBeacon`, chega como texto e sem cabeçalho). Até 64 mil letras. |
| 43 | `rx_demonstracao_site` | O pedido, o IP (vira resumo md5 com sal antes de gravar) e o navegador (só a família e o tipo de aparelho ficam). |
| `rx_demonstracao_site` | página | **abrir:** só clínica, "Dr./Dra.", médico, especialidade, cidade, cor e o escopo marcado (nunca a anotação, a mensagem, o lead nem o uso). Link inexistente, desativado, vencido ou com a `demo_links` desligada: a mesma resposta `{ok:false, inativo:true}`. **eventos:** quantos gravou. **escopo / conversar:** `ok`. |
| `rx_demonstracao_site` | `demonstracao_*` | Visita por aba; eventos (até 50 por envio, 600 por visita, 5.000 por link por dia); escolhas do escopo (vale a última); envios ("Enviar para a RXSync", com a foto das escolhas, e "Quero conversar", com o texto). |
| 43 | 02 (Vendas) | Só o `avisar` montado no banco: "🔗 Demonstração aberta" (1ª vez), "💬 Demonstração: quer conversar" (1 a cada 6 horas) e "📋 Demonstração: escopo enviado" (1 a cada 10 minutos), com a clínica e o DEM-N; nunca o médico, o código nem o texto (o `verificar.mjs` confere). Depois da resposta à página, com "continuar se falhar". |
| 43 (banco fora do ar) | página e 01 | O "Atender pedido" segue pela saída de erro: a página recebe na hora `{ok:false, motivo:"indisponivel"}` (e mostra "A demonstração está fora do ar por alguns minutos. Tente de novo daqui a pouco.", PR 3 do `rxsync`); o "Limitar alerta (banco)" deixa sair no máximo 1 alerta por hora pelo "Parar com alerta (banco)" (workflow 01), com a contagem das falhas na memória do workflow, como no 50 (DEC-124). O `verificar.mjs` confere o caminho de erro. |
| 03 | `rx_demonstracao_limpar` | O uso sai 180 dias depois do último acesso; o link inteiro, quando também já venceu há 180 dias; os contadores de código errado em 2 horas. |

## Visual e identidade (DEC-156, entrega 4 do novo front)

- **Visual:** todas as páginas públicas usam o Âncora: `assets/ancora/tokens.css` (cores e tamanhos) antes do estilo da
  página e `assets/ancora/site.css` (a ponte das classes antigas para o Âncora) depois. A página inicial tem o bloco
  "Âncora" no fim do estilo dela. Branco predominante, sem área escura grande, sem degradê nem sombra de cartão, a marca
  (petróleo) só no botão principal, no link e no selecionado, o verde só para "deu certo", Figtree nos títulos e Inter
  no resto. O texto da Política e dos Termos não mudou (só o visual da Política e da v7).
- **Molde F:** o `contratar.html` (5 passos) e o `onboarding.html` (7 etapas) têm "Passo N de M" e "‹ Voltar" no alto,
  "Continuar" fixo embaixo no celular e terminam em "Confira suas respostas", com "Alterar" que volta ao passo.
- **Identidade:** em todas as páginas públicas (as 7 versões dos Termos inclusive, que só ganham as linhas do cabeçalho),
  favicon de 32 e 512 px, ícone da Tela de Início de 180 px (`assets/icones/`, gerados do logo, que não mudou) e
  `theme-color` branco; prévia de compartilhamento (`og:*` e `twitter:*`) com a `assets/og-rxsync.png` refeita (1200×630,
  fundo branco, logo e a frase principal, sem degradê nem o verde do WhatsApp). A página 404 é nova.
- **Conferência:** o `verificar_site.mjs` trava se uma página ficar sem favicon, sem ícone da Tela de Início, sem
  `theme-color` branco ou, nas públicas, sem a prévia; o teste `site_identidade.mjs` abre cada uma e confere que os
  ícones carregam, sem bloqueio da regra de segurança.
- **SEO (P8):** o título, a descrição, os preços visíveis, as perguntas frequentes e os dados estruturados de
  Organização e de Software já estavam como a P8 pede; o `robots.txt` e o `sitemap.xml` também. A verificação no Google
  Search Console e no Bing precisa de uma conta do Jean (ficou fora desta entrega; ver "Fora do escopo" do plano).
- **GEO (DEC-210, 10/11/2026):** o `robots.txt` com os robôs pelo nome, o `lastmod` conferido, sete ofertas nos dados
  estruturados (a Implantação completa à parte e o anual em 12 vezes), conferidas com o `precos_oficiais.json`, e a aba
  "A RXSync" nas Dúvidas ("O que é a RXSync?", "Para quem é?", "Quanto custa?" e "Como funciona?", também no FAQPage;
  19 perguntas). O Bing, as 8 perguntas do mês e o canal "IA" do Analytics ficam com o Jean, no [docs/geo.md](../geo.md).

### Entrega 5: a Central e a demonstração por link

- **Central (`central/`):** visual claro do Âncora, com os nomes do painel (detalhes em `central-design.md`); `theme-color`
  e manifest brancos, os ícones de `assets/icones/`; a Figtree e a pasta `central/fontes/` saíram.
- **Demonstração (`demo/clinica/`):** a entrada, a central da demo, o escopo e o manual carregam o `comum/ancora.css`
  depois do estilo da página: branco e neutro, Inter até 600, cantos de 8 e 12 px, sem vidro nem sombra de cartão, a
  faixa da demonstração (no alto) clara, e o escuro só pelo botão do tema. A cor da clínica continua sendo o acento,
  porque a demonstração mostra a marca da clínica. O app do paciente (`app/`) não carrega esse arquivo e não mudou.
  As 4 páginas têm os ícones e o `theme-color` branco; a entrada tem a prévia refeita (`comum/previa.png`, 1200×630,
  fundo branco, logo, a frase e o desenho do app, sem sombra) e as linhas `twitter:*`.
- **Logo dos e-mails:** `assets/email/rxsync-email.png` (96 px, fundo branco), usado por todos os e-mails (ver
  `clientes.md`, "E-mails no visual novo"). O PR do site entra antes do PR dos e-mails.
- **Conferência:** o `verificar_site.mjs` acrescenta a Central e as 4 páginas da demonstração à identidade (e a prévia
  da entrada da demonstração); o `site_identidade.mjs` abre as 5 e confere que os ícones carregam, sem bloqueio.

### Página inicial pela P7 (26/10/2026)

Conferida contra a P7, a P8, a P9 e a P6 no celular (relatório em
[`docs/auditorias/2026-10-26-landing-page.md`](../auditorias/2026-10-26-landing-page.md), com as fotos de antes e
depois em `docs/front/fotos/landing-390-*.png`).

- **Primeira tela:** uma chamada só ("Testar 7 dias grátis, sem cartão") e o link para a demonstração; o "Começar
  grátis" do alto só aparece no celular depois que o botão do título sai da tela. Desde a DEC-174 (31/10/2026), o celular
  ilustrativo aparece também no celular, abaixo dos botões. O aviso de cookies (`assets/css/consentimento.css`, o site todo) é mais baixo no celular, com o mesmo texto.
- **Ordem:** topo, faixa de confiança (24 h, passagem para a equipe, LGPD, só o administrativo), teste da assistente,
  calculadora (com os 2 números do problema dentro, desde a DEC-198; `#problema` e `#dores` ficam como marcadores), como
  funciona, o que ela faz, o painel da clínica (`#gestao`, antes "Para você"; DEC-201), segurança, planos, dúvidas e a chamada final. "Sua equipe no controle" saiu na DEC-198
  (os cartões foram para "O que ela faz": "A equipe assume quando quiser" e "Sua agenda ou a nossa"). Os depoimentos continuam escondidos (DEC-167: quando houver, sóbrios, sobre agenda e tempo da equipe, sem resultado clínico, com autorização por escrito, primeiro de secretária ou gestora).
- **Planos:** o Gestão primeiro no celular, a comparação de 8 linhas abaixo dos cartões e a lista completa em "Ver tudo
  o que inclui"; os preços continuam vindo do `precos_oficiais.json`.
- **Implantação completa (DEC-182; a "taxa de implantação" abaixo é a da DEC-164, substituída):** a caixa abaixo dos
  planos diz o que ela inclui (configurar com a clínica, conectar o WhatsApp, deixar o painel pronto e 1 ano de suporte no
  WhatsApp, em dias úteis) e que, no teste grátis, ela é feita durante o teste e só é cobrada se a clínica continuar
  (Termos v8, 4.5 e 4.11). O treinamento de até 90 minutos e a rodada de ajustes no 1º mês são de todos os planos (Anexo
  I, item 1), na lista do Essencial.
- **Taxa de implantação (DEC-164, `rxsync` #87, 27/10/2026; histórico):** a caixa "O que a implantação de R$ 999 inclui", abaixo dos
  planos, lista o que ela paga (configurar a assistente com as regras da clínica, conectar o WhatsApp, treinar a equipe a
  distância em até 90 minutos e uma rodada de ajustes finos no primeiro mês) e quando é cobrada (uma vez só, no mensal; no
  teste, só se continuar; sem o teste, depois da implantação aprovada; isenta no anual, cobrada se sair antes dos 12
  meses). A mesma explicação está na pergunta "Por que existe a implantação de R$ 999?" das Dúvidas (texto e FAQPage).
  Tudo dos Termos v7 (4.2 a 4.5, 5.1, 11.1 e Anexo I, item 1). Antes, o texto dizia "no plano anual, não há
  implantação", que não batia com os Termos (isenta, com a recomposição da 4.4). Fotos de antes e depois:
  `docs/front/fotos/taxa-390-*.png`.
- **Frases (P9):** saiu "você aprova tudo o que ela responde"; a conformidade com o CFM é dita sem exagero ("se
  apresenta como atendimento automatizado").
- **Peso:** nenhuma letra acima de 600; a página baixa 123 KB comprimidos (eram 157) e carrega em 1,7 s num 4G lento.
- **Medir:** o Google Analytics só conta quem aceita os cookies; os testes criados estão completos na Central
  (Análise › Crescimento). Ligar a visita ao teste e o teste A/B ficam na #203.

### A seção do painel na página inicial (04/11/2026, DEC-201)

A etapa 3 de 3 da página do painel (DEC-198, DEC-199 e DEC-200). O lugar, o `#gestao` e o título ficam:
- **rótulo** "O painel da clínica" (era "Para você"), o mesmo texto do link do menu e do rodapé;
- **um print**: a tela Resultados da "Clínica Exemplo" (`assets/painel-da-clinica/resultados-*.webp`, os mesmos da página
  do painel), com `loading="lazy"`: só é baixado quando a pessoa chega na seção, e a abertura não pesa mais. Saíram os
  desenhos em código (o painel com números e a conversa de WhatsApp com "Confirmar" e "Cancelar", que não existem no
  WhatsApp: lá a confirmação é a resposta "sim"; os botões só existem no chat do painel) e os estilos deles;
- **os 4 pontos** iguais à página do painel: "tempo da 1ª resposta"; "O que a assistente responde" (era "Ajustes na hora",
  que se confundia com "Ajustes da agenda"); o resumo da agenda "no horário que você escolher"; e "Antes de mudar algo, ele
  mostra o que vai mudar e pede a sua confirmação" (sem o "sempre": a confirmação é uma instrução à IA, regra 3 do 13);
- **o link "Ver o painel por dentro"** para `/painel-da-clinica/` (`data-cta="painel_ver_por_dentro"`, o `click_cta` de
  sempre); o `scroll_depth` da página continua igual.
- **Medidas:** a seção caiu de 1.747 para 1.596 px no celular (820: 1.526 → 1.349; 1280: 1.027 → 842); a página, de 20.019
  para 19.868 px no celular; a abertura, de 256 para 254 KB. O print (26 KB; 63 KB em tela 2x) chega ao rolar. Fotos em
  `docs/auditorias/fotos/2026-11-04-secao-painel/`.

### A moldura de celular, os preços e os ícones (04/11/2026, DEC-202)

- **Moldura** (`.moldura`, um componente só, nas proporções do iPhone 18 Pro Max, sem marca): a conversa do topo (360 px;
  320 px no celular, onde a conversa agora cabe inteira a 360, 390 e 430 px) e o print de `#gestao` (260 px; 340 px no
  computador, com o texto mais largo: colunas de 1,15 e 0,85). O "Teste a assistente agora" fica sem moldura.
- **Preços:** "R$" com espaço fixo (`&nbsp;` no texto, `\u00a0` nos scripts) na página inicial, no contratar, na página
  do anúncio e no onboarding; o `verificar_site.mjs` acusa "R$ " com espaço comum (fora o painel, a Central, os Termos e
  as demonstrações).
- **Planos:** a caixa da Implantação com 2 itens e uma frase; o rodapé com 4 itens ("Troca de plano e ajustes pelo
  painel"); a nota das mensagens igual à Dúvida "Como as mensagens são contadas?" ("avisamos perto do limite e, se passar,
  …").
- **Ícones:** favicon de 32 e 512 com margem, 180 quadrado de fundo inteiro e os novos `rxsync-maskable-192/512.png` nos
  manifests do painel e da Central (`purpose` "any" e "maskable").
- **Desde a DEC-203:** a moldura está no `assets/ancora/moldura.css` (página inicial e `/painel-da-clinica/`), com uma
  escala só: 320 px no celular; de 768 px em diante, até 340 px sem passar da altura da tela menos 80 px (mínimo 320);
  numa coluna estreita, a largura da coluna. Os 8 prints de celular da página do painel ficam na moldura, todos em
  390×844; o print do iPad fica sem moldura. O "R$" com espaço fixo vale também no app do painel.

### Página inicial depois dos testes do Jean (31/10/2026, DEC-174 e DEC-175)

Itens 1 a 12 da #225 (`rxsync` #103; fotos em `docs/planos/fotos/etapa1-*.png`):
- o rótulo do topo sem pílula; todo botão com o texto e a seta centrados, também em duas linhas (o `site_celular.mjs`
  confere em 360, 390 e 430 px); o "Começar grátis" do topo numa linha; o menu do celular diz "Entrar no painel";
- **sem a barra fixa de baixo**;
- o celular com a conversa abaixo dos botões no celular (440 px de altura, sem os cartões flutuantes), a conversa em
  menos de 3 s com "digitando…" antes de cada resposta;
- o topo com a digitação da parte verde do título e a grade de pontos que reage ao dedo ou ao mouse (`canvas`, só
  quando o topo está na tela; nada com "reduzir movimento");
- "Para você" centrado no celular e no iPad em pé; a lista embaixo dos planos alinhada à esquerda, uma frase por linha;
- a calculadora sem a frase da implantação;
- o botão do chat igual ao do Chatwoot (`assets/consentimento.js` e `assets/css/consentimento.css`): 64 px, o balão
  cheio, a cor `#0A5148` (a mesma do widget no Chatwoot, passo M1), um ponto discreto e o balão "Dúvidas? Fale com a
  gente" uma vez por visita (`sessionStorage`); o `sdk.js` é baixado sem rodar e sem cookie com a página parada
  (`requestIdleCallback`, só na página inicial, que tem o chat dentro) e o chat começa a carregar no `pointerdown`;
- o rodapé da página inicial e dos guias e os dados estruturados mostram "RXSync Tecnologia e Automação em Saúde — CNPJ
  52.970.673/0001-78" (sem o `legalName`). A Política v20 e os Termos v8 seguem na etapa 5 (DEC-175).

### Contratação e onboarding depois da auditoria de fluxo e design (01/11/2026, DEC-187)

[Relatório](../auditorias/2026-11-01-fluxo-e-design.md):
- **contratar:** a "Implantação completa" saiu do "Confira suas respostas" e foi para o passo 1, logo abaixo do preço; marcada,
  o preço diz "+ R$ 999 da Implantação completa, uma vez só" (o valor da tabela `precos`); o Confira ganhou a linha
  "Implantação completa" com "Alterar" e ficou com 3 caixas (Termos, Anexo II e novidades) (FD-33);
- **onboarding:** a tela final manda tocar em "Criar senha", o nome do botão do painel (FD-19).

## Guias (DEC-172): como um guia nasce

```mermaid
flowchart LR
  LT[docs/front/guias.md<br/>lista de trabalho] --> PR[PR no rxsync:<br/>guias/_fonte/endereço.md]
  PR --> M[node scripts/guias_montar.mjs]
  MO[guias/_fonte/molde.html<br/>topo, rodapé e 10 peças] --> M
  CSS[assets/ancora/guias.css] -.-> PG
  M --> PG[guias/endereço/index.html]
  M -->|só publicados| SM[sitemap.xml]
  M -->|só com 1 publicado| GI[guias/index.html<br/>página Guias]
  M -->|só com 1 publicado| IX[index.html:<br/>Guias no menu e no rodapé]
  PG -->|chamada, origem guia-endereço| CT[contratar.html] --> W20[20: origem_clique]
  V[verificar_site.mjs] -.->|confere| PG
  T[guias_telas.mjs] -.->|testa| PG
```

- **Fonte:** `guias/_fonte/<endereço>.md` no `rxsync`, um arquivo por guia, com o cabeçalho e o texto, que usa as peças
  pelo nome. A pasta começa com "_" e o GitHub Pages (Jekyll ligado, sem `.nojekyll`) não a publica, o que foi conferido
  com o Jekyll do GitHub Pages em 28/10/2026. No mesmo teste: o `CLAUDE.md` vira página (`/CLAUDE.html`) e fica também o
  texto cru em `/CLAUDE.md`; o `README.md` não vira página (`/README.html` dá 404), mas o texto cru fica em `/README.md`.
  Por isso o `CLAUDE.md` e o `README.md` do site não têm nada interno.
- **As 10 peças** (`guias/_fonte/molde.html`; como escrever no `guias/_fonte/LEIA-ME.md`):
  - `resposta-curta` (o começo);
  - `na-rxsync` (como a RXSync faz);
  - `passos`, `tabela` (rola só dentro da caixa), `aviso` e `modelo-de-mensagem`;
  - `imagem` (arquivo do site, com o texto alternativo e o tamanho);
  - `perguntas` (as do cabeçalho; as mesmas vão nos dados estruturados);
  - `chamada` (o teste grátis, com a origem do clique);
  - `cartao-de-guia` (outro guia publicado).
- **Página de guia:**
  - **no topo:** a assinatura "Equipe RXSync", a data de publicação e a de revisão; o menu inteiro do topo só a partir de
    1280 px, como na página inicial (abaixo disso, o menu ☰), porque em 1024 e 1280 px ele quebrava em duas linhas;
  - **no computador:** o índice à esquerda (os `##` do texto), a leitura de até 680 px e, a partir de 1200 px, o cartão
    "Teste na sua clínica" à direita;
  - **no celular:** uma coluna, o índice recolhido no topo (`<details>`), sem barra fixa embaixo. O menu do topo também
    abre com `<details>`.

  Visual do Âncora: Figtree 600 só nos títulos (40 e 28 px; no celular, 30 e 24), Inter no texto (17 px, linha de 28),
  a marca só no botão, no link e no selecionado, cartão sem sombra, alvos de 44 px. As medidas de leitura ficam no
  `guias.css`, com nome (`--guia-…`), porque o `tokens.css` também é do painel e da Central.
- **Página Guias** (`guias/index.html`): o título, os temas como âncoras (Atendimento, Agenda e faltas, Regras e dados;
  só os que têm guia), os cartões dos guias e a chamada (origem `guias`).
- **Cada página leva:**
  - a regra de segurança do `scripts/csp.mjs`;
  - a identidade (favicon, ícone da Tela de Início, `theme-color` branco e a prévia de compartilhamento);
  - o endereço canônico;
  - os dados estruturados: o artigo, o caminho Guias › título e as perguntas frequentes, iguais às da página.
- **O molde também monta o topo e o rodapé da página do painel** (DEC-200): o menu do celular e o rodapé de todas as
  páginas do molde têm "O painel da clínica"; o rodapé só leva "Preferências de cookies" onde há Google Analytics (a página
  do painel; os guias não guardam nada). O `verificar_site.mjs` acusa se o topo ou o rodapé da página do painel sair do molde.
- **Rascunho** (`rascunho: sim`): a página é gerada (para o Jean conferir no endereço), com noindex e a faixa "Rascunho",
  e fica fora do sitemap, da página Guias e dos relacionados.
- **O link "Guias" do site:** só com pelo menos um guia publicado, o montador põe "Guias" no menu do celular e no rodapé
  do `index.html`, e no menu do computador a partir de 1280 px. Em 1024 px, o menu da página inicial já ocupa a largura
  toda; com o "Guias", passaria 52 px. Sem guia publicado, o `index.html` fica exatamente como está.
- **O `verificar_site.mjs` confere:**
  - a página gerada bate com a fonte (como no painel);
  - nada de "melhor", "garante" ou "100%";
  - todo número com "(fonte: …)" no mesmo trecho (o modelo de mensagem e a imagem ficam de fora);
  - nenhum link interno quebrado;
  - endereço publicado nunca muda (compara com o `sitemap.xml` da `main`);
  - rascunho com noindex e fora do sitemap;
  - nenhum script além dos dados estruturados;
  - a chamada com a origem;
  - o estilo sem cor solta, sem peso acima de 600, sem sombra de cartão nem degradê;
  - "revisado em" com mais de 6 meses vira aviso, sem travar.
- **Testes:**
  - o `scripts/guias_telas.mjs` (no `testes_tela.mjs`) testa o primeiro guia publicado em 360, 390, 820 e 1280 px, o
    índice e o menu do celular, a tabela (se houver), a chamada com a origem e a página Guias e o "Guias" da página
    inicial em 360, 1024 e 1280 px (com os rascunhos tratados como publicados);
  - o `site_celular.mjs` passa por todas as páginas de guia.
- **Um PR por guia.** O mapa só muda aqui quando muda o molde, o montador ou as regras.
- **Fontes dos guias:** antes do texto, cada guia tem a pesquisa de fontes em `docs/front/guias-fontes.md` (o número
  citável, o limite, o que pode e o que não pode afirmar). O guia só usa o que está lá, e termina com a seção "Fontes".
- **Guias publicados (lote 1, 28/10/2026):** `paciente-sem-resposta-whatsapp` e `whatsapp-pessoal-e-da-clinica`
  (Atendimento), `reduzir-faltas-consultorio` e `agendamento-pelo-whatsapp` (Agenda e faltas), `ia-whatsapp-clinica-cfm`
  (Regras e dados) e `mensagens-prontas-recepcao` (Atendimento). A origem do clique de cada um é `guia_<endereço>`, cortada
  em 30 letras (por exemplo, `guia_paciente_sem_resposta_wha`).

## Regra de segurança do navegador (CSP) de cada página (PR C da #191, DEC-152)

Toda página publicada tem a regra; o `verificar_site.mjs` recusa página sem ela. A regra mora no `scripts/csp.mjs` do
site (a lista das páginas e o que cada uma pode chamar, com o motivo).

| Página | Além do próprio site, pode chamar | Por quê |
|---|---|---|
| `painel/index.html` (DEC-156) | o n8n; o QR (`data:`); o manifest (`manifest-src 'self'`) | o painel |
| `autoedicao.html` | nada (só o próprio script e estilo) | a passagem para `painel/` |
| `contratar.html` | o n8n, a BrasilAPI, o Google Analytics (com aceite); os Termos num quadro (`frame-src 'self'`) | contratação, CEP e CNPJ, medição |
| `onboarding.html` | o n8n, o Google Analytics (sem a query) | o formulário de implantação |
| `conectar.html` | o n8n; o QR (`data:`) | o link de conexão |
| `conta-excluir.html` | o n8n | a confirmação da exclusão |
| `index.html` | o n8n, o Google Analytics, o chat (`app.rxsync.com.br`: script, janela, `wss`, imagens); estilos livres | o teste ao vivo, o formulário, a medição e o chat; o widget do Chatwoot põe os próprios estilos |
| `teste.html` | o chat (`app.rxsync.com.br`); estilos livres | o mesmo do chat |
| (no `contratar`, `onboarding` e `conectar`) | sem o chat | o botão do chat abre `/?suporte=1` numa aba nova (`data-chat-fora`) |
| `demo/clinica/` | o n8n (`/demonstracao`) | o registro de uso da demonstração por link |
| `privacidade.html`, `termos/2026-10-v7.html` | nada | estáticas |
| `404.html` | nada (só o estilo, as fontes e o ícone do site) | a página "não encontrada" |
| `guias/` (DEC-172) | nada: nenhum script (`script-src 'none'`), só os estilos e as fontes do site; gravada pelo `guias_montar.mjs` | os guias não têm JavaScript |
| `guias/_fonte/molde.html` | nada (`default-src 'none'`) | é só o molde dos guias (a pasta não é publicada) |
| `termos/2026-10-v1..v6.html` | nada; estilos livres | só a regra, sem mexer no texto (comparado letra por letra) |
| `central/fonte/pagina.html` | nada (`default-src 'none'`) | é só a fonte da Central |
| `central/index.html` | a regra própria da Central (DEC-068) | — |
| `demo/drandrepontes/` | **sem regra** (exceção escrita na trava) | a demonstração do Dr. André não muda mais (DEC-153) |

Também no PR C: o `t` do onboarding sai do endereço de origem que vai ao Google Analytics (como o `ref`). A trava
"nenhuma página sem regra" do `verificar_site.mjs` fixa as 14 páginas que a `demo/drandrepontes/` tem hoje
(`ANTIGA_PAGINAS`): uma página nova ali também precisa da regra, e uma que sair tem de sair da lista. A fonte da Central
(`central/fonte/pagina.html`) precisa da regra `default-src 'none'`, que o `central_montar.mjs` troca pela de verdade.

## Pontos de atenção

Só anotações.

**Celular Android (27/10/2026, `rxsync` PR das telas do celular; relatório em `docs/auditorias/2026-10-27-telas-celular.md`):**
- **Página inicial:** num Android de 360 px, o topo saía cortado à direita: o botão "Testar 7 dias grátis, sem cartão" não
  quebrava linha (347 px) e alargava a coluna. Agora o botão quebra linha no celular, com menos espaço interno até 374 px.
- **Letra maior do Android (130%, o mesmo que 277 px):** a escolha Mensal/Anual, a faixa "Em resumo" e o "Começar grátis"
  da barra do topo (que escondia o botão do menu) cabem na tela.
- **Termos v1 a v7:** a tabela larga rola dentro dela e o endereço longo quebra linha, pelas folhas
  `assets/css/termos-2026-10-v*.css` (o texto não muda). A página do 404 também cabe.
- **Claro sempre:** o escurecimento automático do Android (Chrome e Samsung Internet) escurecia todas as páginas, porque
  `color-scheme: light` não impede isso. Agora é `only light`, no `tokens.css`, no Âncora da demonstração, nas folhas dos
  Termos e num meta das páginas que não carregam o `tokens.css`. O escuro continua só pela escolha da pessoa.
- **Teste novo `scripts/site_celular.mjs`:** as páginas públicas em 360 px não rolam para o lado nem cortam o que passa da
  borda, no Chrome e no Safari.

**PR A da #191 (`rxsync` #78, Merge em 23/10/2026):** o `?ref=` da prospecção fora do Google Analytics (N-36, código);
a regra de segurança do navegador (CSP) no painel, a primeira página depois da Central (N-39; o `scripts/csp.mjs` grava a
regra e o `verificar_site.mjs` confere; detalhe no [painel](painel.md)); os testes de tela no GitHub em todo PR do site
(trabalho "Testes de tela" do `conferir.yml`: 19 testes, com o n8n simulado, N-37), com o `painel_entrada.mjs` esperando
por condição (N-61) e os testes novos da contratação e do painel › Pacientes (N-70); na demonstração por link, o
"Abrir Água" (e os outros botões do assistente que abrem uma folha) passa a abrir a folha depois da troca de aba (a
animação da troca apagava a folha); README com todas as pastas (N-48), `sitemap.xml` com as datas de 22/10 (N-67) e os
comentários sem número de achado (N-51; o `verificar_site.mjs` recusa). As outras páginas ganharam a CSP no PR C (`rxsync` #79).

**PR 2 da ordem de 22/10/2026 (`rxsync` #76, Merge em 22/10/2026, 20h44):** a Política v18 (DEC-143 e DEC-144), as
telas do painel (pausa, acessos e fim do contrato, ver [painel](painel.md)) e da Central (enviar conversas, histórico do
painel, mini testes e "fora da saúde", ver [central](central.md)), o aviso curto na demonstração do Dr. André, o
tratamento do `ok: false` do registro dela, o Chart.js no próprio site e os textos do W-07 e do W-08. O
`verificar_site.mjs` passa a acusar script de CDN fora da `demo/` e a conferir a versão da Política e as promessas que
saíram dela.

1. **Só por um projeto Enterprise:** as 14 páginas da pasta `demo/` do site e o workflow **42 - Site - Datalog da demo** (webhooks `/demo-log`, `/demo-salvar` e
   `/demo-log-ver`, tabelas `demo_*` e funções `demo_*` do `sql/025`). Não detalhado. Desde 16/10/2026 (DEC-089), a
   página do escopo tem o botão "Aplicar Pacote V1 · pós-reunião"; o `/demo-salvar` passa a receber o pacote aplicado
   dentro de `marcacoes.pacote` e de `total.pacote`, que a `demo_salvar` já guarda inteiros (sem mudança no 42 nem no SQL).
   Desde 16/10/2026 (DEC-090), a demonstração usa o nome **AG Melhor Versão** e a identidade visual do Dr. André (logo em
   `demo/drandrepontes/comum/marca/`, ilustrações em `comum/ilustracoes.js`, app com as abas Início, Evolução e Equipe);
   o 42 recebe os mesmos eventos (as telas do app mantêm os mesmos ids, mais `#alcool` e `#revista`, que são novas).
   Desde o `sql/059` (#99, W-03; DEC-134 e DEC-135): o IP fica só resumido (`demo_ip_resumo`: 200.150.x.x), o registro
   de cada aparelho é apagado 90 dias depois do último uso (`demo_limpar`, no 03), e há limites por aparelho (5 mil
   eventos e 50 envios por dia), de aparelhos novos (200 por dia) e do total (500 mil eventos); o `demo_ler` devolve no
   máximo 20 mil eventos. Desde o `rxsync` #76: o aviso curto na entrada (uma vez por aparelho; a marca `ag-aviso-privacidade` = `1` no navegador, sem dado pessoal) e o registro que lê o `ok: false` (com `interno`, o lote volta para a fila; com limite ou formato, é descartado). Teste: `rxsync/scripts/demo_registro.mjs`.
2. **`/email-recebido` fica em modo observar** (DEC-138; a recusa, o J-40, foi abandonada pelo Jean em 26/10/2026,
   DEC-160). O 41 confere a assinatura do Resend no banco (`rx_resend_assinatura`), conta e segue; ele confia no que
   busca no próprio Resend pelo `email_id`. Se o segredo nunca foi colado, chega no Telegram, 1 vez por dia, o aviso de
   que ele "ainda não foi cadastrado" (anotado na #203 para calar, se incomodar). Desde o #194, o Telegram leva só o aviso e o domínio do remetente (N-34,
   DEC-154); as execuções do 41 que dão erro ainda podem guardar o e-mail buscado, pelo prazo do servidor (7 dias, #98).
3. **A sede não bate com o cadastro do CNPJ, e o rodapé não tem rua nem número.** O site, o JSON-LD e a Política dizem
   "Florianópolis/SC"; o cadastro público do CNPJ (consultado em 20/10/2026) diz Canoinhas/SC e não mostra a rua (MEI).
   O Decreto 7.962/2013 (art. 2º) pede endereço físico. Decisão do Jean (20/10/2026, DEC-111): fica "Florianópolis/SC",
   sem rua nem número (risco aceito).
4. **A prospecção aborda salões, mas a página inicial é só de saúde** (#149).
5. **Demonstração por link (43, DEC-125): quem tem o link grava uso.** O código do link é o único segredo: quem o recebe
   encaminhado abre a demonstração com o nome da clínica e grava visitas e eventos falsos, até os limites (50 visitas por
   IP por dia, 600 eventos por visita, 5.000 por link por dia). A origem do navegador e o `x-rxsync-origem` não provam
   nada (como o W-07). Na Central, desativar o link é um toque. A Central mostra por aparelho (código aleatório), não por
   pessoa.
6. **Formulário da AVX (DEC-128): dados no Telegram, sem prazo para apagar.** O aviso leva nome, e-mail, telefone e
   mensagem e fica no chat do Telegram até alguém apagar à mão; as execuções do 41 e do 02 que dão erro também guardam os
    dados, pelo prazo do servidor (7 dias depois do ajuste do J-39, #98); as que dão certo, não (DEC-061, DEC-129 e DEC-134). A Política de
    Privacidade da AVX está em rascunho (`avxautomacao` #4), com esses prazos "a confirmar". O cabeçalho `x-avx-origem` não
    prova nada (como o W-07): quem copiar o formulário manda avisos falsos, sem limite por hora. Se o Telegram falhar no
    Bot AVX e no reserva, o aviso se perde sem alerta (o visitante já recebeu "ok", porque o 02 responde ao 41 na hora).
7. **Os limites por IP do 43 juntam quem divide o IP** (rede da clínica, operadora do celular): 30 códigos errados numa
    hora travam aquele IP por até 1 hora, inclusive para o link certo.
8. **O chat abre numa aba nova na contratação, no onboarding e na conexão do WhatsApp** (`rxsync` #79, DEC-152). Quem
   está no meio de um desses passos vai para a página inicial para conversar; o que já foi digitado fica na aba de
   origem. Nas três páginas, a regra de segurança não deixa o widget do Chatwoot carregar ali.

**Auditoria "pente fino" de 19/10/2026** (cruzamentos de 20, 21 e 22/10/2026, [`docs/auditorias/`](../auditorias/LEIA-ME.md), DEC-118):
o W-07 e o W-08 (#161) e o N-07 (#101, as promessas sem prova na Política) saíram com o `rxsync` #76. O cabeçalho
`x-rxsync-origem` continua só um filtro de robôs simples: os textos deste mapa e da DEC-050 dizem isso.

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-003](../decisoes.md#dec-003) · Mudança no site e no n8n: um PR em cada, n8n primeiro
- [DEC-009](../decisoes.md#dec-009) · A demonstração do Enterprise continua no site público
- [DEC-011](../decisoes.md#dec-011) · Política v8: só o link para os Termos
- [DEC-042](../decisoes.md#dec-042) · Mini teste sem CAPTCHA, com limites
- [DEC-047](../decisoes.md#dec-047) · Como mudar a Política e os Termos
- [DEC-050](../decisoes.md#dec-050) · Datalog da demonstração: temporário e separado
- [DEC-053](../decisoes.md#dec-053) · Central RXSync: o que é, o que fica fora, fases e prazos (pedido de demonstração 180 dias)
- [DEC-061](../decisoes.md#dec-061) · Pedido de demonstração: Telegram sem dados; o 41 não guarda execuções que dão certo
- [DEC-129](../decisoes.md#dec-129) · Telegram em HTML com o texto escapado em todos os bots; o 02 não guarda as execuções que dão certo
- [DEC-062](../decisoes.md#dec-062) · Entrada na Central simplificada: e-mail + senha + código no Telegram particular
- [DEC-063](../decisoes.md#dec-063) · Recursos por clínica: o plano + liberações (rx_recursos); Enterprise não se libera
- [DEC-068](../decisoes.md#dec-068) · Central redesenhada: seções, navegação, sistema de design "Âncora" e CSP
- [DEC-076](../decisoes.md#dec-076) · Medição da prospecção: o que cada mensagem guarda, funil e classificação sem telefone
- [DEC-083](../decisoes.md#dec-083) · Política v10 publicada e balanceamento assinado: travas no banco e chaves liberadas; disparo desligado
- [DEC-125](../decisoes.md#dec-125) · Demonstração por link: uma demonstração genérica com o nome da clínica, o uso registrado e o Telegram com a clínica
- [DEC-128](../decisoes.md#dec-128) · Formulário do site da AVX pelo workflow 41: só no Telegram (categoria avx), com os dados, fora do banco e da Central
- [DEC-091](../decisoes.md#dec-091) · Link de pagamento fixo, marcação de "paga" e filtro de não pagas
- [DEC-092](../decisoes.md#dec-092) · Asaas da clínica: link por consulta, chave cifrada, aviso conferido por clínica, separado do 30 e do 31
- [DEC-093](../decisoes.md#dec-093) · Importação da agenda por planilha, no molde da DEC-040
- [DEC-089](../decisoes.md#dec-089) · Demonstração: Pacote V1 pós-reunião na página do escopo, sem mudar o escopo
- [DEC-090](../decisoes.md#dec-090) · Demonstração do Dr. André: nome AG Melhor Versão e identidade visual dele
- [DEC-094](../decisoes.md#dec-094) · Link de conexão do WhatsApp com prazo; limite no "reenviar" do painel
- [DEC-097](../decisoes.md#dec-097) · Entrada do painel com e-mail e senha; o link antigo para quando a clínica cria a senha
- [DEC-101](../decisoes.md#dec-101) · Sem checagem pública de e-mail na contratação
- [DEC-111](../decisoes.md#dec-111) · Página inicial só com promessas que têm prova (auditoria de 20/10/2026)
- [DEC-112](../decisoes.md#dec-112) · Google Analytics e chat do site só depois do aceite
- [DEC-113](../decisoes.md#dec-113) · Termos v6 e Política v15: equipe no mesmo número, aceite no painel e Google Analytics com aceite
- [DEC-114](../decisoes.md#dec-114) · Exclusão da conta pelo painel: link por e-mail, confirmação, limites, prova e "Baixar meus dados"
- [DEC-117](../decisoes.md#dec-117) · Site: SEO, fonte no próprio site, página inicial nova, cartões dos planos (#78) e Política v16
- [DEC-134](../decisoes.md#dec-134) · Dados pessoais fora do Telegram e os prazos que faltavam
- [DEC-135](../decisoes.md#dec-135) · Site: teto no mini teste, limites com trava e o registro da demonstração
- [DEC-143](../decisoes.md#dec-143) · Política de Privacidade v18: o que muda e quando vale
- [DEC-144](../decisoes.md#dec-144) · Política v18 também declara a IA da Central, tira o backup da seção 8 e cita o recebimento de e-mails
- [DEC-150](../decisoes.md#dec-150) · Termos v7 no banco antes do site: a chave `termos_v7` (nível 3, data gravada uma vez) e as duas regras (contrato novo × quem já é cliente)
- [DEC-151](../decisoes.md#dec-151) · Política v19 e Termos v7: sem promessa de backup diário nem de atualização periódica
- [DEC-152](../decisoes.md#dec-152) · CSP em todas as páginas do site; estilos livres só no chat e nos Termos v1 a v6; a demonstração do Dr. André fica de fora
- [DEC-154](../decisoes.md#dec-154) · E-mail recebido: o Telegram leva só o aviso e o domínio do remetente; o e-mail se lê no Resend
- [DEC-153](../decisoes.md#dec-153) · O projeto do Dr. André não muda mais (o repositório vai ser excluído)
- [DEC-160](../decisoes.md#dec-160) · Resend: a recusa do `/email-recebido` foi abandonada; o 41 fica em `observar`
- [DEC-164](../decisoes.md#dec-164) · Taxa de implantação de R$ 999 mantida e explicada no site
- [DEC-165](../decisoes.md#dec-165) · Plano Gestão: o selo continua "Recomendado"
- [DEC-172](../decisoes.md#dec-172) · Guias do site: um PR por guia, fonte em Markdown, montador, rascunho, endereço fixo e nenhum JavaScript
- [DEC-187](../decisoes.md#dec-187) · Depois da auditoria de fluxo e design: "Precisa de você", o painel em 400 KB com a FAQ à parte, sem "Cobrar a Implantação completa", o 02 renomeado
- [DEC-191](../decisoes.md#dec-191) · Consent Mode básico, os eventos recomendados (`sign_up` principal), a chegada pelo anúncio, a página do anúncio com noindex, o Search Console pelo arquivo HTML e a faixa branca da demonstração
- [DEC-198](../decisoes.md#dec-198) · Revisão de texto da página inicial: sem "Sua equipe no controle", o problema dentro da calculadora, 15 Dúvidas, nenhuma marca de sistema, o teste como Gestão e o FAQPage conferido
- [DEC-199](../decisoes.md#dec-199) · A página do painel (/painel-da-clinica/): prints do próprio painel com uma clínica inventada, o chat do assistente de gestão só com o texto fixo, sem preço, link só no rodapé
- [DEC-200](../decisoes.md#dec-200) · A página do painel com o topo e o rodapé dos guias (montados pelo molde), o link no menu do celular e no rodapé dos guias, o caminho nos dados estruturados, o scroll_depth e "Preferências de cookies" (também na página do anúncio)
- [DEC-201](../decisoes.md#dec-201) · A seção "O painel da clínica" (#gestao) da página inicial: o print da tela Resultados no lugar dos desenhos, sem a conversa de WhatsApp com botões, os 4 pontos alinhados à página do painel e o link "Ver o painel por dentro"
- [DEC-202](../decisoes.md#dec-202) · A moldura de celular da página inicial, a seção do painel com o texto mais largo, o "R$" com espaço fixo, os planos mais curtos e os ícones com margem e maskable
- [DEC-203](../decisoes.md#dec-203) · A moldura comum e uma escala só para os celulares do site, os prints do painel na moldura, o "R$" fixo no painel e a entrada igual no painel e na Central
- [DEC-204](../decisoes.md#dec-204) · A retomada e a pausa da equipe sem detalhe que envelhece nos cartões da página inicial, e o teste ao vivo só com a conversa (a agenda de exemplo sai do site e da resposta do 40)
- [DEC-206](../decisoes.md#dec-206) · Política v22 (vigente em 10/11/2026, sem os 30 dias): a eliminação na hora a pedido da clínica, o contrato congelado e o envio da agenda e dos pacientes com as conversas (seção 8)
- [DEC-210](../decisoes.md#dec-210) · GEO: os robôs pelo nome no `robots.txt` (Bytespider barrado) e as páginas de uso fora, o `lastmod` conferido, uma oferta por preço nos dados estruturados, a aba "A RXSync" nas Dúvidas, um PR por guia e sem `llms.txt`
