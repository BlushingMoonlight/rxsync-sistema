# Site (páginas e workflows 40 a 49)

[← Mapa](README.md)

O site público (repositório `rxsync-website`, GitHub Pages, domínio do `CNAME`): cada página, o que ela chama no n8n, e os
workflows que atendem só o site. O painel da clínica (`/painel/`, DEC-156) tem página própria: [painel-novo.md](painel-novo.md); a página do painel antigo saiu (DEC-213, [painel.md](painel.md)).

## Páginas

```mermaid
flowchart LR
  IDX[index.html] -->|mini teste| W40[40]
  IDX -->|formulário| W41[41]
  IDX -->|chat da Maria| W45[45]
  IDX -->|Contratar| CON[contratar.html<br/>criar a conta]
  PB[precos/ e painel-da-clinica/] -->|Contratar| CON
  GU[guias/ e material/clinica/] -->|Contratar| CON
  PB & CON -->|chat da Maria| W45
  CON -->|conta_pedir, conta_confirmar| W20[20]
  CON -->|conta criada| PN
  CON -.->|aceite| TER[termos/ e privacidade.html<br/>na versão vigente]
  E1([e-mail do 21]) -->|Entrar no painel| PN
  E2([e-mails antigos]) --> ONB[onboarding.html e conectar.html<br/>só levam ao painel, DEC-301] -->|Entrar no painel| PN
  E3([e-mail do 23]) --> TST[teste.html] -->|chat de teste| CW[Chatwoot] --> W10[10]
  E4([e-mail do 23]) --> PN[painel/<br/>painel da clínica] --> PM[painel-novo.md]
  PN -->|entrar, senha, sair| W29[29]
  PN -->|agenda, pacientes, ajustes| W24[24, 12, 13, 23, 32]
  E5([e-mail do 29: exclusão]) --> EXC[conta-excluir.html] -->|ver, confirmar| W29
  J([Jean]) --> CEN[central/] -->|entrar, telas, ações| W04[04]
```

| Página | Origem | Destino | O que passa |
|---|---|---|---|
| `index.html` | visitante | 40 (`/mini-teste-iniciar`, `/mini-teste-mensagem`) | Seção "Faça o papel do paciente e teste a assistente" (DEC-475): a conversa já aberta com a Clínica Vila Modelo, de exemplo; depois da primeira mensagem, o nome, o WhatsApp e o aceite; até 5 mensagens. O fluxo: [teste-ao-vivo](../front/teste-ao-vivo.md). |
| `index.html` | visitante | 41 (`/formulario-site`) | Seção de contato: pedido de demonstração (fica 180 dias em `pedidos_demonstracao`, com a caixa do WhatsApp e a página de origem desde o `sql/121`, DEC-259; Central › Avisos (Vendas) recebe só "Novo pedido, veja na Central"). |
| `index.html` | visitante | `contratar.html` (sem o plano desde a DEC-285) | Botões dos planos e os "Testar 7 dias grátis". Enterprise abre o formulário ("Falar com a equipe"). O `data-origem` do botão (topo, hero, mini_teste, planos…) fica só para o Google Analytics; a origem do clique não vai mais ao cadastro (saiu com a DEC-224). |
| `contratar.html` | visitante | 20 (`/cadastro`) | Desde a DEC-285 (o CP-3 do cadastro progressivo), só o criar a conta, no molde F: o D1 "Comece os 7 dias grátis" (nome, e-mail, WhatsApp, o aceite único dos Termos e da Política vigentes e a caixa do WhatsApp; ação principal "Criar a conta") manda o `conta_pedir`; o D2 (o código de 6 dígitos que vale 15 minutos, "Reenviar" depois da espera, "Corrigir o e-mail") manda o `conta_confirmar` e, com a conta criada, guarda a sessão do painel só na aba (`sessionStorage`, `painel_sessao`) e abre o `/painel/`, que segue para o primeiro acesso (Sobre a clínica e Conectar o WhatsApp). O WhatsApp que já fez o teste mostra "Este número já tem uma conta", com "Entrar na conta" e "‹ Usar outro número". Sem plano, preço, CPF, CNPJ, endereço nem pagamento: isso vai ao painel. O caminho anterior (plano, faturamento, termos num quadro, pagar) saiu da página; os testes `contratar_fluxo`, `contratar_pagamento`, `contratar_termos` e `contratar_termos_mudaram` saíram, e o teste é o `scripts/testes/contratar_criar_a_conta.mjs`. |
| `onboarding.html` | clínica (os links dos e-mails antigos do 21) | nenhum (desde a DEC-301) | Desde a DEC-301 (o CP-5), uma página sem script, com noindex e `no-referrer`: "O cadastro continua no painel", com "Entrar no painel" (`/painel/#codigo`, a entrada só com o código no e-mail), sem chat e sem Google Analytics; teste `enderecos_antigos.mjs`. Até a DEC-301: molde F desde a entrega 4 (DEC-156): 6 etapas (as listas no modelo escrever › Adicionar desde o PR 5 da #225) e a 7ª, Confira suas respostas, com a aprovação do responsável técnico e o envio. A tela final tem "Conectar o WhatsApp agora" e "Ir ao painel e criar a senha" (no painel, o botão "Criar senha"). `abrir` e `salvar` com o `token_onboarding` do endereço (`?t=`). O Google Analytics recebe o endereço sem o token. |
| `conectar.html` | clínica (os links dos e-mails antigos do 22) | nenhum (desde a DEC-301) | Desde a DEC-301, a mesma página do `onboarding.html` que só leva ao painel (o conectar vive em "Conectar o WhatsApp" do primeiro acesso e em Conta › WhatsApp da clínica). Até a DEC-301: `status`, `qr` (mostra o QR até conectar, só com o WhatsApp desconectado) e `testar` (ambiente de teste), com o `token_conexao`. Link vencido: "Este link venceu" (DEC-094). Depois do go-live, o link só diz "conectado"; o código sai pelo "Reconectar" dentro do painel (DEC-097). |
| `teste.html` | clínica (link do e-mail do 23) | Chatwoot → 10 | Abre o chat do Chatwoot com o `website_token` da caixa de teste (`?token=`); a conversa cai no workflow 10 como uma mensagem de paciente. |
| `painel/` (desde a entrega 3 do novo front, DEC-156) | clínica ("Entrar no painel" nos e-mails do 23, do 24, do 31 e da Central, que levam ao `rxsync.com.br/painel/` desde o `sql/065`, S14) | 29, 24, 13, 12, 23, 32 | O painel. Entrada com e-mail, senha e código no e-mail (29, DEC-097); a sessão vai no cabeçalho `x-rxsync-painel`. No navegador ficam só a sessão (`sessionStorage`, `painel_sessao`) e, com "Lembrar este aparelho", a lembrança (`localStorage`, `painel_lembranca`); o `verificar_site.mjs` confere. Testes: os 27 `scripts/painel_*.mjs` (além do `painel_montar.mjs`, que monta a página) (entre eles `painel_entrada.mjs` e `painel_importar_agenda.mjs`, Agenda › Ajustes da agenda › Integração e planilhas › Importar a agenda de outro sistema, DEC-093), no Chrome e no motor do Safari. Os recursos do Gestão valem pelo `recursos` que o 24 manda (DEC-063). Ver [painel.md](painel.md). |
| `conta-excluir.html` (DEC-114, no ar desde o PR do site depois do `sql/051`) | dono (link do e-mail "Confirme o cancelamento e a exclusão da conta", que vale 24 horas) | 29 (`/painel-entrada`) | O link vem depois do `#` (não vai ao servidor do site nem a lugar nenhum além do 29). `conta_exclusao_ver` ao abrir (só mostra o que vai acontecer); `conta_exclusao_confirmar` no botão. `noindex`, sem Google Analytics nem chat. |
| `guias/` (DEC-172; instalada em 28/10/2026, sem texto) | visitante (Google, link) | `contratar.html` | Os guias do site: uma página por guia (`guias/<endereço>/`) e, com pelo menos um guia publicado, a página Guias (`guias/`). Nada chama o n8n; sem Google Analytics, sem chat e sem JavaScript. A chamada e o cartão "Teste na sua clínica" levam ao contratar (com `data-origem="guia-<endereço>"`, só para o Google Analytics; a origem no endereço saiu com a DEC-224). Com os PRs do lote 1 (28/10/2026), 6 guias publicados; com os do lote 2 (05/12/2026), mais 6, escritos em rascunho, um PR por guia, e publicados juntos pelo último PR do lote (lista e situação em `docs/front/guias.md`); com o lote 3, mais 4, e em 01/01/2027 o guia 17, que compara a RXSync com outras empresas pelo nome, só com o que elas publicam (DEC-605); o guia de exemplo saiu com o primeiro. Ver "Guias" abaixo. |
| `404.html` (DEC-156, entrega 4) | quem abre um endereço que não existe | — | A página "não encontrada" do GitHub Pages, no visual do Âncora, com "Ir para a página inicial" e "Entrar no painel da clínica". Nada roda. |
| `precos/` (DEC-281) | visitante (busca "rxsync preço") | `contratar.html`; `/#contato` (Enterprise) | A página de preços (`rxsync` #191): abertura com o preço a partir de, os planos (Essencial e Gestão, mensal e anual; Enterprise "Sob consulta"), a tabela "Compare os planos" da página inicial, a implantação completa e as condições, as perguntas de preço e contrato e a chamada final; uma chamada só ("Começar grátis", com a origem `precos_pagina_topo`, `precos_pagina_essencial`, `precos_pagina_gestao`, `precos_pagina_final` ou `precos_pagina_menu` no Google Analytics, só depois do "Aceitar"). Os preços só do `scripts/precos_oficiais.json` (o espelho da tabela `precos`); as perguntas do `faq.json` pela lista `pagina_precos` do `faq_abas.json`; o topo e o rodapé do `guias/_fonte/molde.html`, montados pelo `guias_montar.mjs`. O "Preços" do menu do molde e o "Planos e preços" do rodapé (do molde e da página inicial) levam a ela; o menu da página inicial segue em `#planos`. No `sitemap.xml`; o teste é o `scripts/testes/precos_pagina.mjs`. **Pontos de atenção:** mudou um preço, mudam também o `precos/index.html` e as ofertas do JSON-LD dela (o `verificar_site.mjs` acusa); uma resposta nova sobre preço só aparece na página se o id entrar em `pagina_precos`. |
| `termos/` (DEC-281) | visitante (busca) | — | O endereço fixo dos Termos: a cópia da versão mais nova (hoje a v20), indexável, com o `canonical` no próprio `/termos/`, montada pelo `scripts/montar/termos_fixo.mjs` (rodar a cada versão nova; o `verificar_site.mjs` acusa a cópia atrasada). As versões numeradas seguem no ar com noindex, porque o contrato de cada clínica cita a versão aceita; os links do contratar e do painel continuam na numerada. No `sitemap.xml`. |
| `privacidade.html`, `termos/2026-10-v1..v7.html` | — | — | Estáticas. Hoje: Política v51 (DEC-607: a OpenAI deixa de gerar respostas, seção 6; a `rx_politica_vigente` no `sql/377`), com os Termos v20; antes, a v50 (DEC-616: os retornos da assistente, seção 5; as mensagens novas ao paciente, seções 4 e 8; `sql/368`); antes, a v49 (DEC-602: a citação da caixa do WhatsApp, seção 5; `sql/366`); antes, a Política v48 (DEC-561: os retornos no 1º, 3º e 7º dia, seção 5; a cópia a cada 2 dias, seção 8; a `rx_politica_vigente` e a `termos_versoes` no `sql/330`); antes, a Política v47 (DEC-539: o cadastro não concluído fica até 12 meses depois da última mudança, e a pessoa pode pedir para apagar antes, seção 8; a `rx_politica_vigente` no `sql/315`), com os Termos v19; antes, a Política v46 (DEC-534: o que o pedido do código de criar a conta guarda, seção 8; a `rx_politica_vigente` no `sql/310`), com os Termos v19; antes, a Política v45 (DEC-528: sai o lembrete do cadastro por e-mail, seções 3, 5, 6 e 8; a `rx_politica_vigente` no `sql/305`); antes, a Política v44 (DEC-494: a aprovação do responsável técnico é opcional e as cópias de segurança, seções 3, 5 e 8; a `rx_politica_vigente` no `sql/284`), com os Termos v19; antes, a Política v43 (DEC-487: a RXSync pode procurar uma clínica pelo WhatsApp e diz o que guarda dela, o que a assistente conta sobre o contato e o "pare" que apaga na hora, seções 3, 5 e 8; a `rx_politica_vigente` no `sql/276`); antes, a Política v42 (DEC-475: o teste ao vivo com a clínica de exemplo, o nome de quem testa e o contato como condição do teste, seções 3, 5, 6 e 9; a `rx_politica_vigente` no `sql/265`); antes, a Política v41 (DEC-418: a assistente virtual da RXSync pode perguntar, uma vez, como a pessoa conheceu a RXSync e guarda só a fonte, de uma lista fechada, sem o nome de quem indicou, seções 3, 5 e 8; a `rx_politica_vigente` no `sql/230`); antes, a Política v40 (DEC-403: só o nome do plano "Gestão"; `sql/219`) e a v39 (DEC-394: o Google Ads fora do site; `sql/210`); antes, a Política v38 (DEC-288: sai o chat da equipe pelo Chatwoot, seções 3, 6, 8 e 9; a `rx_politica_vigente` no `sql/187`); antes, a Política v37 (DEC-341: o andamento do contato da Maria com quem pediu contato pelo site chega à RXSync e fica 90 dias, seções 3, 5 e 8; a `rx_politica_vigente` no `sql/183`) e Termos v16 (DEC-339); antes, a Política v32 e os Termos v13 (DEC-299: o programa de indicação, Anexo V dos Termos e seções 3 e 8 da Política; o programa começa depois de os Termos v13 valerem para todos); antes, a Política v31 (DEC-291: o chat do site sem a caixa, a base legal do pedido do titular, sem o nome da assistente na janela e, fora do ar, o formulário de contato); antes, a Política v30 (DEC-285: o código no e-mail para criar a conta, o IP de quem pede, os dados de quem paga no painel e o cadastro parado) e Termos v12 (DEC-286: o contratar novo, sem CPF nem CNPJ, com o aceite único; o registro do aceite como o código guarda; um teste por WhatsApp; o painel também só com um código no e-mail); antes, os Termos v11 (DEC-276); antes, a Política v29 (DEC-276: sem a retomada; a pausa de 12, 24 ou 48 horas; o suporte pelo WhatsApp de atendimento; as mensagens da assistente da RXSync ao responsável pela conta durante o contrato e o "pare" que ela avisa à RXSync; antes, a Política v28 da DEC-259 e a Política v27 da DEC-235: o sslip.io também no chat e no WhatsApp; antes, a v26 da DEC-224, sem a prospecção; antes, a v25 da DEC-221, sem a demonstração sob medida, e a v24 da DEC-219) e Termos v9 (DEC-219). Desde o PR C da #191: Política v19 e Termos v7 (DEC-151: sem promessa de backup diário nem de atualização periódica, a Cláusula 6.5 diz que não há rotina de backup e que o Cliente será avisado se passar a haver; sai também o "ambiente de produção separado do de testes" do Anexo II, item 7; Resend no Anexo II; o clique e o código da prospecção, que saiu na v26; "menor privilégio" e bases transitórias como são hoje). Antes: Política na versão 2026-10-v18, publicada em 22/10/2026 e vigente em 23/10/2026 (DEC-143 e DEC-144: pausa e acessos do painel, demonstração sob medida, IA da Central, aviso interno sem dados de pacientes salvo o aviso de urgência que não chega, fornecedores, prazos novos, fim do contrato, e as promessas sem prova fora; a v17, DEC-125: a demonstração por link, seções 3, 3.2, 6, 8 e 9; a v16, DEC-117: fontes no próprio site e a equipe no painel; a v15, DEC-113: o Google Analytics só com o aceite do aviso de cookies e o chat só no toque, seções 3 e 9; a v14, DEC-093: a importação da agenda, seções 4.1 e 8, que estava num ramo antigo e entrou no Lote C; a v13, da DEC-097: entrada do painel com e-mail, senha e código, o armazenamento no aparelho, seções 3, 3.1, 6, 8, 9 e 10; a v12 trouxe o Asaas da clínica, DEC-092; a v11, o link de pagamento, DEC-091). Termos da época: v6 (DEC-113: a equipe responde pelo mesmo número, Cláusula 10.3 e Anexo IV; importação de pacientes disponível, Anexo I; dois fatores como são hoje, Anexo II, item 7), que vale na hora para novas contratações e, para quem já é cliente, em 20/11/2026 ou antes, no aceite pela tela "Termos atualizados" do painel, na criação da senha ou ao conectar o Asaas (`aceites_documentos`); as anteriores (v1 a v5) ficam para quem aceitou antes. |
| `central/` | Jean | 04 (`/central`) | Central RXSync, o painel do administrador: uma página só (`central/index.html`), com as fontes do próprio site (Inter, `assets/fontes/`; a pasta `central/fontes/` saiu na entrega 5), as cores do `assets/ancora/tokens.css`, o `manifest.webmanifest` branco (Tela de Início do iPad) e nenhum script de terceiros nem Google Analytics; a regra de segurança (`<meta>`) é conferida por `scripts/montar/central_csp.mjs`. Entrada: e-mail + senha + código no e-mail de cadastro (DEC-186; antes, o mensageiro da DEC-062). Seções (DEC-068): Hoje, Clientes, Financeiro e Saúde do sistema (Operação); Crescimento, Métricas, Uso e limites, Avisos e Agregados (Análise); Segurança, API (Enterprise) e Ajustes da Central (Administração); e o assistente da Central. Os nomes antigos (Início, Dinheiro, Funil, Sessões, Chaves) saíram. A aba Clientes completa (fase 4, DEC-063 a DEC-065, PR #43) está publicada: cada bloco da ficha só aparece com a sua chave ligada, e os dados sensíveis (CPF, CNPJ, faturamento, aceite) ficam numa tela à parte (`#sensivel/...`), nunca no armazenamento do navegador. Redesenho aprovado (DEC-068): seções, navegação e sistema de design em [central-design.md](central-design.md); a página está no ar, montada de `central/fonte/` pelo `central_montar.mjs`, no visual claro desde a entrega 5 do novo front (DEC-156). Ver [central.md](central.md). |
| `index.html`, `contratar.html`, `precos/`, `painel-da-clinica/` (o `onboarding.html` e o `conectar.html` até a DEC-301) | visitante | 45 (`/chat-maria`) | O chat do site, o chat da Maria (DEC-266, passo 15; DEC-291): o botão do canto (abaixo de 1024 px, o "Falar no chat" do menu ou do fim do `contratar.html`, DEC-499) abre a janela na própria página (`assets/chat-maria.js` e `assets/css/chat-maria.css`, carregados pelo `consentimento.js`), com o título "RXSync" e a linha "Atendimento automatizado", sem o nome da Maria nem "assistente virtual"; ao abrir, a ação `estado` (até 5 segundos, DEC-291, só "Abrindo o chat…" enquanto espera, sem campo para escrever; sem o "sim", de novo a cada abertura; sem resposta ou com "não", a janela mostra "Abrir o formulário de contato", que leva ao formulário de demonstração da página inicial, o 41: na própria inicial, rola até ele; nas páginas com `data-chat-fora`, abre `/#contato` numa aba nova, sem perder o cadastro); a dúvida, o nome e o WhatsApp, sem caixa (DEC-291: no lugar dela, "Vamos continuar pelo WhatsApp."), vão na ação `enviar` (até 10 segundos; sem resposta, "Não consegui enviar" e "Tentar de novo"), com a página sem a query e a campanha da aba. Nada fica no navegador. O Google Analytics, só depois do "Aceitar": `abrir_chat` e `enviar_chat`, sem dado. Ver "45: o chat da Maria". |
| `index.html`, `contratar.html` (o `onboarding.html` até a DEC-301) | visitante | Google Analytics | Visitas e eventos: na página inicial, `click_cta`, `iniciar_teste`, `click_cta_plano`, `trocar_ciclo`, `click_cta_form`, `abrir_chat_demo`, `generate_lead` (só o formulário), `usar_calculadora`, `scroll_depth` e os `mini_teste_*`; no `contratar.html`, desde a DEC-285, só o `begin_checkout` (sem valor) e o `sign_up` (método `codigo_email`, a conversão principal do Google Ads, DEC-191); o `checkout_etapa_*`, o `purchase`, o `link_pagamento_exibido` e o `pagamento_confirmado_na_pagina` saíram com o contratar anterior. O `scroll_depth` mede outra página desde a revisão de texto de 03/11/2026 (DEC-198: a página ficou cerca de 6% mais baixa no celular). Desde a DEC-112, só depois de "Aceitar" no aviso de cookies (`assets/consentimento.js`, escolha em `localStorage`, `rx_cookies`); antes disso, ou com "Só os necessários", o script do Google não carrega e os eventos são descartados. "Preferências de cookies" no rodapé reabre o aviso. Desde a DEC-191: **Consent Mode básico** (`consent default` negado; o "Aceitar" libera só `analytics_storage`, `ad_storage` e `ad_user_data`, antes do `config`; `ad_personalization` sempre negado, sem remarketing); o aviso de cookies cita o Google Analytics e o Google Ads (medir as visitas e os anúncios); Política v21 (Google Ads só para medir os anúncios); os eventos recomendados junto dos de sempre (`begin_checkout` ao sair do passo 1 do contratar, `sign_up` no teste criado, a conversão principal do Google Ads, `purchase` no pagamento confirmado na página, com o código da contratação, e `generate_lead` só no formulário; o mini teste ficou só com `mini_teste_inicio`); o gclid e as UTMs de chegada ficam na aba (`rx_chegada`) e vão na primeira página vista depois do "Aceitar" (a origem curta que ia ao 20 na contratação saiu com a DEC-224). Teste: `scripts/testes/site_analytics_visitas.mjs`. "Preferências de cookies" (`data-cookies`, aberto pelo `consentimento.js`) no rodapé das quatro páginas com Google Analytics: a inicial, a do painel, a de Preços e o `contratar.html` (um rodapé só com o botão), conferido pelo `verificar_site.mjs` (DEC-200). |
| `assistente-whatsapp-clinica/` (até 19/12/2026, a página do anúncio, DEC-191) | quem tem o endereço antigo | `index.html` | Desde 19/12/2026 (decisão do Jean, DEC-514), só leva à página inicial: uma página sem script, sem Google Analytics e sem chat, com `noindex, follow`, canônica na página inicial e "toque aqui" de apoio; os parâmetros do endereço (UTMs, gclid) não passam, então anúncio aponta direto para a página inicial. Fora do `sitemap.xml`, e nenhuma página do site a linka (o `verificar_site.mjs` confere). O Search Console é verificado pelo TXT `google-site-verification` do domínio. O `verificar_site.mjs` trava quando uma página do sitemap muda sem o `lastmod` (DEC-210). |
| `painel-da-clinica/` (DEC-199, DEC-200) | quem está decidindo | `contratar.html`; `/#planos`; `/#contato` | A página do painel: abertura ("A agenda, os pacientes e a assistente da clínica, num lugar só.", a Assistente no celular e, do iPad em diante, a Agenda da semana ao lado), o assistente de gestão (chat em texto que se escreve sozinho, com o toque em "Confirmar", o cartão "O que mudou" e o resumo da agenda no WhatsApp; para com "reduzir movimento"), um dia na clínica, a clínica inteira, a tabela dos planos (sem preço) e a chamada final. Desde a DEC-497, as telas são as do computador, em janelas grandes, pelo `scripts/fotos/site_prints.mjs` (no celular, as do celular). Os prints vêm do próprio painel (`scripts/fotos/painel_prints.mjs`, a "Clínica Exemplo" inventada: nomes abreviados, e-mails `@clinica.exemplo`, telefones mascarados), em WebP 1x e 2x, carregados sob demanda; o `verificar_site.mjs` confere os arquivos, o texto alternativo e o tamanho, e avisa quando o painel mudou depois dos prints (`prints.json`). Indexada, no `sitemap.xml`. Desde a DEC-200: o topo e o rodapé do site são os dos guias, montados pelo `scripts/montar/guias_montar.mjs` a partir do `guias/_fonte/molde.html` (entre as marcas "topo do site" e "rodapé do site"; o "Começar grátis" do topo; o rodapé com "Preferências de cookies"), o `guias.css`, os dados estruturados (Organization, WebPage e o caminho Início › Painel da clínica, sem FAQ) e o `scroll_depth` (25, 50, 75 e 90%, só depois do "Aceitar"). Links: o rodapé e o menu do celular da página inicial, o rodapé e o menu do celular dos guias e da página Guias (no computador não cabe: 1.078 px em 1024 e 1.215 px no topo de 1.160 px em 1280). A seção da página inicial vem depois. |
| `material/clinica/` (pedido do Jean, 23/12/2026) | a clínica interessada, que repassa ao sócio, ao contador e à recepção | `contratar.html`, `/#contato` e `precos/` (com `utm_source=material`, `utm_medium=pdf`, `utm_campaign=material-clinica`); os Termos e a Política | A apresentação institucional: um documento A4 de 16 páginas (o que é, como funciona, a assistente, a agenda e as integrações, o painel, os lembretes, os resultados, a LGPD, o CFM, a implantação, os planos sem preço, as perguntas e o contato), com as fontes no pé de cada página; no celular, uma coluna só. Fora da busca (`noindex`, fora do `sitemap.xml`), sem JavaScript e sem link em nenhuma outra página. As telas vêm do próprio painel, com dados inventados (`scripts/fotos/material_prints.mjs`), e o `verificar_site.mjs` avisa quando o painel mudou depois delas. O PDF sai da página (`scripts/montar/material_pdf.mjs`) e nunca entra no repositório: a Action "Material de vendas" (`material.yml`) o põe, no Merge, no Release `material-de-vendas` do `rxsync-website`, sempre no mesmo endereço. Mudou o site, os Termos ou a Política: confira a página do documento que os cita. |
| `index.html` | visitante | — | Desde a DEC-111: só promessas com prova (convite do Google para todos, DEC-026; ajustes como no Anexo I dos Termos; risco de bloqueio do WhatsApp como nos Termos 10.2, sem oferecer a API oficial; segurança só com o que o `docs/lgpd/promessas.md` comprova; números da Meta e do BMJ fiéis às fontes, sem o "7x"); rodapé com razão social, CNPJ, e-mail e "Florianópolis/SC", sem rua nem número (decisão do Jean; ver ponto de atenção 7). |

Todas as chamadas ao n8n mandam o cabeçalho `x-rxsync-origem: rxsync-site-2026` (o `/cobrar-agora` também, desde a #71). Em todo pull
request do site, o GitHub roda `scripts/conferir/verificar_site.mjs` (links internos, JSON, todas as páginas no mesmo n8n, nada de
`localhost`, a CSP de cada página, a identidade e as regras da P12 do painel e da Central; ver "Visual e identidade") e os
testes de tela no Chrome (e os do painel também no motor do Safari). Com a DEC-117 (PR do site depois do `sql/051`): título, descrição e dados estruturados novos, `sitemap.xml`
com as páginas públicas, `noindex` em `conectar.html` e `conta-excluir.html`, a verificação do Search Console pelo
TXT do domínio, e as fontes (Figtree e Inter) servidas do próprio site, sem o Google Fonts (nos Termos v1 a v6 só o
`<head>` muda). Também estão no site: `robots.txt` (desde a DEC-210, cada robô de busca e de treino pelo nome, liberado; o Bytespider barrado; as páginas de uso, `/painel/`, `/central/`, `onboarding.html`, `conectar.html`, `contratar.html`, `conta-excluir.html` e `teste.html`, fora para todos; o `verificar_site.mjs` confere; desde a DEC-408, o `llms.txt` na raiz, no formato do llmstxt.org, também conferido por ele), `sitemap.xml` (a página inicial, a página do painel, a política, a página Guias e os guias publicados, que entram pelo `guias_montar.mjs`, DEC-172; o `lastmod` conferido a cada PR, DEC-210); desde o `rxsync` #184, o `verificar_site.mjs` confere também, em cada página do `sitemap.xml`, que o `canonical` é o próprio endereço, o título tem até 60 letras e a descrição até 155 (a Política fica de fora), e o `guias_montar.mjs` usa o `titulo-busca` do guia no título da página, os municípios por UF
(`assets/municipios/`, usados no painel em Feriados). A pasta `demo/` saiu (DEC-214 e DEC-221).

## Workflows do site

| Nº | Workflow | Dispara | Lê | Grava | Chama | Serviços externos |
|---|---|---|---|---|---|---|
| 40 | Site - Mini teste | webhooks `POST /mini-teste-iniciar` e `POST /mini-teste-mensagem` (`index.html`) | `mini_teste`, `avisos_internos_dia` | `mini_teste`, `avisos_internos_dia` | 02 | Anthropic |
| 41 | Site - E-mail e formulário | webhooks `POST /email-recebido` (Resend), `POST /formulario-site` (`index.html`); a cada 10 minutos (o e-mail da AVX) | `config_segredos` (pela função da assinatura) | `pedidos_demonstracao` (`rx_central_pedido_gravar`) | 02 | Resend |
| 42 | Site - CRM escrito pela Maria | webhook `POST /maria/crm` (a Maria, com o cabeçalho `x-ml-chave`, a mesma do 46 e do 48) | `config_segredos` (o SHA-256 da chave), `central_config` (`crm_maria`, `crm_procurados`), `maria_bloqueados`, `cadastro` e as fontes dos leads (`rx_crm_sincronizar`) | `crm_leads`, `crm_atividades`, `crm_recebidos`, `crm_etapas_resultado` (`rx_crm_receber`, `sql/274`) | — | — (ligado pelo `sql/276`, DEC-487; sem o `SIM`, 503) |
| 43 | Site - Agenda do CRM para a Maria | webhook `POST /maria/crm/agenda` (a Maria, com a chave de leitura, a mesma do 49) | `config_segredos`, `central_config` (`crm_maria`), `crm_leads` (`rx_crm_agenda`, `sql/274`) | `maria_estado_registro` (o limite, somado ao do 49) e o CRM acertado com os fatos | — | — (ligado pelo `sql/276`, DEC-487; sem o `SIM`, 503) |
| 44 | Site - Avisar a Maria | todo minuto | `maria_saida`, `config_segredos` (`rx_maria_saida_lote`); `chat_pedidos` (`rx_chat_atrasados`, `sql/125`); `central_config`, `config_segredos`, `maria_saida` (`rx_chat_queda_aviso`, `sql/145`) | `maria_saida` (`rx_maria_saida_resultado`, que também apaga a dúvida do pedido do chat entregue); `estado_workflows` (`44_chat_queda`, a hora do último aviso da queda) | 02 (a falha, sem dado pessoal; o pedido do chat não entregue em 10 minutos, em Vendas, com a dúvida e sem o contato; o chat fora do ar pela fila parada, em Alertas, uma vez por hora, sem dado pessoal, DEC-293; a cópia do banco atrasada, `rx_copia_aviso`, em Alertas, uma vez por dia, DEC-511) | a API da Maria (`/webhook/api/v1/eventos`), em uso desde 07/12/2026 (DEC-260) |
| 45 | Site - Chat da Maria | webhook `POST /chat-maria` (a janela do chat em `assets/chat-maria.js`) | `central_config`, `config_segredos`, `maria_saida` (`rx_chat_estado`); `central_acesso` (o e-mail do Jean) | `chat_pedidos` e, com a Maria atendendo, `maria_saida` (`rx_chat_pedido_gravar`, `sql/125`) | 02 (Vendas: com a Maria, sem a dúvida; na reserva, com a dúvida, Q-CM-7) | Resend (na reserva, um e-mail ao Jean sem dado pessoal, dentro do teto do dia, DEC-267) |
| 46 | Site - Pessoa que saiu da Maria | webhook `POST /maria/saida` (a Maria, com o cabeçalho `x-ml-chave`) | `config_segredos` (o SHA-256 da chave), `cadastro`, `mini_teste`, `pedidos_demonstracao`, `chat_pedidos` (o telefone de quem tem o código) | `maria_saiu_recebidos`, `maria_bloqueados`, `maria_saida` (o que ia à pessoa desiste) (`rx_maria_pessoa_saiu`, `sql/134`) | — | — (ligado, com a mesma chave do 48; sem a chave, 503, DEC-278) |
| 48 | Site - Lead atualizado pela Maria | webhook `POST /maria/lead` (a Maria, com o cabeçalho `x-ml-chave`, a mesma do 46) | `config_segredos` (o SHA-256 da chave), `central_config` (`maria_lead_atualizado`), as fontes dos leads (`rx_maria_ref_telefone`, `rx_leads`) | `maria_lead_eventos`, `leads_marcas` (a marca da Maria) (`rx_maria_lead_atualizado`, `sql/182`) | — | — (ligado pelo `sql/185`; sem o `SIM`, 503, DEC-341) |
| 49 | Site - Estado para a Maria | webhook `POST /maria/estado` (a Maria, com o cabeçalho `x-ml-chave`: a chave de leitura, separada da do 46 e do 48) | `config_segredos` (o SHA-256 da chave de leitura), `central_config` (`maria_estado`), `maria_saida` e `maria_bloqueados` (quem ela conhece), `cadastro`, `central_whatsapp`, `uso_mensagens`, `conta_exclusoes`, o funil dos leads (`rx_leads_funil`) e `maria_lead_eventos` (`rx_maria_estado`, só leitura, `sql/225`; a `relacao` e o `etapa_codigo`, `sql/260`, DEC-463; o `agenda_volta_em`, com a `grade_horarios`, a `grade_medicos`, os bloqueios e os feriados, `sql/278`, DEC-489) | `maria_estado_registro` (a hora, o tipo, o código e o resultado; `rx_maria_estado_pedido`) | — | — (ligado pelo `sql/227`, DEC-413; antes, 503 até o `SIM`, DEC-410) |
| 47 | Site - Retomada do cadastro | de 15 em 15 minutos | `cadastro`, `aceites_documentos`, `conta_codigos` | `maria_saida` (o conectar) (`sql/153`, `sql/305`) | — | — (a chave `retomada_maria_conectar` está ligada desde o `sql/191`, DEC-348) |
O 42 (Site - Datalog da demo) existia só pela demonstração do antigo cliente Enterprise e saiu com ela (DEC-221, #267).

## 42 e 43: o CRM dos leads com a Maria (sql/273 e sql/274, DEC-485 e DEC-486)

Ligado: as chaves `crm_maria` e `crm_procurados` nasceram em `NAO`, só mudam por SQL num PR e foram a `SIM` com a Política v43 (`sql/276`, DEC-487). A Maria só manda alguém depois que o Jean ligar o lado dela (`rxsync.crm` e `rxsync.crm_procurados`).

```mermaid
flowchart TD
  M[Maria] -->|POST /maria/crm: a pessoa, o que aconteceu, a ação adiada, o preço| E[42]
  E -->|rx_crm_receber: chave, campos, limite, repetido, versão| C[(crm_leads e crm_atividades)]
  E -->|o LEAD- e o retrato, com a versão| M
  F[O site, a conta, o pagamento] -->|a cada 5 minutos e ao abrir a tela: rx_crm_sincronizar| C
  J[Jean, na Central: 04] <-->|rx_central_crm| C
  C -->|crm.mudou e crm.saiu, pela maria_saida| W[44] --> M
  M -->|POST /maria/crm/agenda: o que vence hoje e é meu?| L[43] --> C
  M -->|pare ou esquecer| S[46] -->|apaga o lead e o contato nas fontes| C
```

- **A etapa sai dos fatos**, numa função só (`rx_crm_pessoas`); a Maria e a Central nunca escrevem a etapa, só o que aconteceu.
- **O quadro (`sql/285`, DEC-496):** o `crm.atividade` aceita também `precisa_jean` (por que só o Jean resolve, ou `nao`), `mostrou` (`preco`, `link`) e os fatos `resolvido`,
  `retorno_marcado`, `reuniao` e `interesse`, que não são mensagem e não mudam o último contato. O retrato leva `quadro`, `coluna` e `precisa_jean`. Na carga, a pessoa nasce
  com a Maria, sem ação e sem data. O que o Jean pegou para si só ele devolve (409 `versao_velha`).
- **Um número é uma pessoa:** o mesmo e-mail com outro número entra "junto de" quem já está, e o "pare" de um só apaga e bloqueia o que é do número dele (`sql/276`, DEC-487).
- **Quem a Maria procurou** (a origem `procurada`, ou a base `legitimo_interesse`) entra desde a Política v43 (a `crm_procurados`, `sql/276`, DEC-487).
- **O contrato** das cinco portas (42, 43, 46, 48 e 49): [`api/rxsync-maria.v1.json`](../api/rxsync-maria.v1.json).

## 40: mini teste da assistente

```mermaid
flowchart LR
  IDX([index.html:<br/>a conversa aberta]) -->|nome, WhatsApp<br/>e aceite| I[Validar e<br/>conferir limites]
  I --> MT[(mini_teste)]
  I -->|teto do dia| AD[(avisos_internos_dia)]
  IDX -->|mensagem| M[Gastar 1 de 5<br/>mensagens]
  M -->|urgência: resposta fixa,<br/>sem IA| MT
  M --> IA[Claude]
  IA --> MT
  I & M --> TG[02 Vendas e Alertas]
  I -->|sem a Maria configurada, DEC-520| EJ[Resend: e-mail ao Jean]
```

| Origem | Destino | O que passa |
|---|---|---|
| `index.html` | 40 (`/mini-teste-iniciar`) | Desde a DEC-475: o nome, o WhatsApp (com DDD de verdade, celular ou fixo) e o aceite, obrigatórios (antes: a especialidade, a clínica, quem atende e o WhatsApp; a página antiga ainda aberta continua valendo), e a página de origem (com a campanha e, desde a DEC-325, o domínio de onde a pessoa veio, como `?ref=google.com`). Precisa do cabeçalho `x-rxsync-origem`, que só filtra robôs simples (está no código público; W-07): a proteção são os limites no banco. |
| 40 | `mini_teste` | Cria o teste com a Clínica Vila Modelo (14 especialidades, no "Validar cadastro") e uma agenda de exemplo de 6 dias úteis, sem feriado, que fica só no servidor, para a IA (desde a DEC-204, a resposta ao site leva só a sessão e a clínica de exemplo; `rx_mini_teste_criar`, desde o `sql/059`: os limites conferidos com uma trava, W-06). Limites: 3 testes por WhatsApp e 8 por IP em 24 h, 300 no total por dia. Apaga testes com mais de 90 dias. |
| 40 | `avisos_internos_dia` e 02 | Bateu o teto de 300: aviso em Alertas, uma vez por dia. Teste começou e terminou: só a origem, a especialidade pedida e se agendou, em Vendas; o nome, o WhatsApp e a conversa ficam na Central › Leads (desde o `sql/124`; antes, em Crescimento, DEC-134). |
| 40 | Resend (ao Jean) | Com a Maria configurada, este e-mail não sai mais (DEC-520, `rx_lead_email_cota`): quem conta ao Jean é ela, e o contato que não chegar a ela em 10 minutos vai pelo e-mail de emergência do 01. O teto de 30 por dia saiu. Sem ela: desde a DEC-261, o teste que começa manda na hora um e-mail ao endereço dos alertas da Central (`central_acesso`), com o nome, o WhatsApp, a origem (só a campanha, sem o identificador do clique), a caixa do WhatsApp e o link do lead na Central (`central/#leads/w-<telefone>`, desde o `sql/124`). Sai depois da resposta ao visitante, com "continuar se falhar". Só este e-mail interno leva os dados. |
| `index.html` | 40 (`/mini-teste-mensagem`) | Código da sessão e a mensagem. Reserva 1 das 5 mensagens (teste de até 6 horas, uma mensagem por vez) e, desde o `sql/059`, 1 das 8 chamadas à IA do teste (`rx_mini_teste_reservar`; W-01, DEC-135). |
| 40 | Anthropic → `mini_teste` | A IA descobre a especialidade pelo que a pessoa pede, responde com as regras dela e, se marcar, devolve o agendamento (só vale um horário livre daquela especialidade); a especialidade pedida fica no teste. Sinal de urgência: o "Montar conversa" reconhece, a IA nem é chamada, vale o texto fixo com o 192 e o 188 e nada é marcado, também com o limite gasto ou o teste vencido (DEC-475). À IA vai só o primeiro nome. Quem responde é o Claude Haiku 5.5; se ele falhar, demorar ou responder fora do formato, a mesma mensagem vai uma vez ao Sonnet 5.6 (DEC-607). O consumo da resposta vai também à `ia_uso` (origem 40, "Registrar o uso (mini teste)", que continua se falhar; DEC-430, `sql/240`). Desde a DEC-324, o pedido diz que os valores são de exemplo: ela só fala de valor se perguntarem, sempre como exemplo, e termina cada resposta oferecendo o horário da avaliação (o clínico fica com o profissional); desde a DEC-439, não afirma integração que não existe nem a API oficial: o "Ler resposta" tira a frase e põe o texto aprovado; desde a DEC-204 o site não tem mais a agenda de exemplo e só conta o agendamento para a medição (a consulta aparece na resposta da assistente). Falhou: devolve a mensagem gasta (a chamada continua contando: com 8, o teste para). Na 5ª mensagem, o aviso (sem dados) vai para Vendas. Desde o `sql/156` (DEC-309), o "Salvar conversa" soma também o consumo da resposta, só números (`tokens_entrada`, `tokens_cache` e `tokens_cache_escrita`, do `usage` da OpenAI), para medir o cache de prompt; o pedido à OpenAI não muda. Sobre outro sistema de agenda (DEC-505): diz que a RXSync não sincroniza, que a agenda pode ser trazida e, para quem não quer trocar, o link; a frase da IA que afirma integração é trocada por esse texto (o ControleODONTO tem o dele). |

## 41: e-mail recebido e formulário do site

```mermaid
flowchart LR
  RS([Resend: e-mail chegou]) -->|/email-recebido| F[Só as caixas<br/>da RXSync]
  F --> B[Buscar o e-mail<br/>completo no Resend]
  B --> SUP[02 Suporte<br/>só o aviso e o domínio]
  RS -->|DEC-445| AX[As caixas da AVX:<br/>junta por 30 minutos]
  AX --> SUP
  IDX([index.html:<br/>formulário]) -->|/formulario-site| P[Montar pedido<br/>de demonstração]
  P --> VEN[02 Vendas<br/>só o aviso, sem dados]
  VEN --> PD[(pedidos_demonstracao<br/>180 dias)]
  PD -. não gravou .-> VEN2[02 Vendas<br/>pedido não guardado]
  PD -->|sem a Maria configurada, DEC-520| EJ[Resend: e-mail ao Jean]
```

| Origem | Destino | O que passa |
|---|---|---|
| Resend | 41 (`/email-recebido`) | Aviso de e-mail recebido. Desde o PR 1 de 22/10/2026 (DEC-138): o Webhook responde 200 na hora (sempre) e guarda o corpo cru; a assinatura svix é conferida no banco (`rx_resend_assinatura`; modo em `config_segredos`, que fica em observar: a recusa foi abandonada, DEC-160), com a contagem do dia em `estado_workflows` (`41_assinatura`) e um aviso por dia em Alertas. Desde o `sql/070` (S16 da #203), o motivo `sem_segredo` (o segredo nunca colado) só entra na contagem, sem aviso. Segue só se o destinatário for uma das duas caixas da RXSync e vier o `email_id`. O que o `contato@rxsync.com.br` manda ao `jean@` (o alerta e o pedido do próprio sistema) não vira aviso (DEC-503); o resto avisa, também o que ele manda ao `contato@` (o alarme do 01 quando o 02 falha) e outro endereço do domínio. |
| 41 | Resend → 02 | Busca o e-mail no Resend (confirma o remetente) e manda para Suporte só "📧 Chegou e-mail de alguém @dominio", com só o domínio de quem mandou: sem o endereço, o nome, o assunto e o texto, que podem ser ou citar paciente (N-34, DEC-154). O e-mail inteiro se lê no Resend (Emails › Received), onde o Jean lê todos (DEC-230). No fim do aviso, duas marcas de 8 letras (um resumo do assunto e da mensagem que não deixa ler nenhum dos dois): só o mesmo e-mail junta em "N vezes" na Central (DEC-406, `sql/223`). |
| Resend | 41 → 02 | As caixas da AVX (DEC-445, a exceção do Jean ao ADR 0011): "📧 Chegou e-mail no sac@ da AVX, de alguém @dominio. Leia no Resend", em Suporte. O `sac@` e o `privacidade@`, sempre; as outras, só o que parece de pessoa. O que parece golpe no `sac@` diz "Parece golpe, não abra link nem anexo". O e-mail não é buscado nem encaminhado, e nada dele vai ao aviso além do domínio. Um aviso por caixa a cada 30 minutos: os que chegam nesse meio saem juntos, pelo "A cada 10 minutos (e-mail da AVX)" (na memória do workflow, só a conta e os domínios). O que sai dos domínios da casa não avisa. |
| `index.html` | 41 (`/formulario-site`) | Pedido de demonstração (plano escolhido, contato). Recusado sem o cabeçalho do site, que só filtra robôs simples (W-07); a proteção é o limite de 30 por hora no banco. |
| 41 | 02 | Só "📋 Novo pedido de demonstração, veja na Central › Leads" (Crescimento até o `sql/124`) (era o "Funil" da Central até o PR B de 27/10/2026, S8), em Vendas: sem nome, clínica, e-mail, WhatsApp nem `wa.me` (DEC-061). |
| 41 | banco | Desde o `sql/059` (W-04, DEC-135): antes do aviso, `rx_central_pedido_conferir` confere o limite de 30 pedidos por hora. Fora dele: o pedido não é gravado e o "não foi guardado" sai no máximo uma vez por hora; banco fora: avisa do mesmo jeito. |
| 41 | Resend (ao Jean) | Com a Maria configurada, este e-mail não sai mais (DEC-520, `rx_lead_email_cota`): quem conta ao Jean é ela, e o contato que não chegar a ela em 10 minutos vai pelo e-mail de emergência do 01. O teto de 30 por dia saiu. Sem ela: desde a DEC-261, depois da resposta ao formulário, o pedido manda na hora um e-mail ao endereço dos alertas da Central (`central_acesso`), com o nome, a clínica, o e-mail, o WhatsApp, o plano de interesse, o sistema de agenda, a origem (só a campanha), a caixa do WhatsApp e o link do lead na Central (`central/#leads/w-<telefone>`, desde o `sql/124`). Fora do limite de 30 por hora, não sai. Só este e-mail interno leva os dados. |
| 41 | `pedidos_demonstracao` | **Depois** do aviso (02), com "continuar se falhar": nome, clínica, e-mail, WhatsApp (só dígitos), sistema e plano. No máximo 30 por hora. Apagado em 180 dias pelo 03 (Política v9, seção 8; DEC-053). Aparece na Central (Crescimento, bloco Pedidos). |
| 41 | 02 | Se a gravação falhou (banco fora) ou o limite já estava cheio: "⚠️ … não foi guardado", sem dados (o do limite, no máximo uma vez por hora). |
| 41 | execuções do n8n | O 41 não guarda execuções que dão certo (DEC-061); os pedidos e e-mails não ficam mais nelas. |

## 44: o aviso à Maria (sql/122 e sql/123, DEC-260 e DEC-261)

O site grava primeiro e avisa a Maria depois, por uma fila com reenvio (seções 8.3 a 8.6 do plano da Maria, no
`marialuisa-sistema`). Os gatilhos do banco põem o evento na `maria_saida` na mesma gravação do 20, do 40 e do 41; o 44
manda todo minuto.

```mermaid
flowchart LR
  C20[20: lead / aceite] -->|gatilho| F[(maria_saida)]
  C40[40: 5ª mensagem, ou<br/>30 min da última] -->|gatilho / lote| F
  C41[41: pedido de demonstração] -->|gatilho| F
  C45[45: pedido do chat] -->|gatilho| F
  C47[47: conta que não conectou] --> F
  CO[02, 23, 30, 33 e o CRM:<br/>aviso ao Jean, WhatsApp caiu, pagou,<br/>atrasou, mudou no CRM] --> F
  F -->|todo minuto, só com a URL e a chave| W[44]
  W -->|x-ml-chave| M[Maria: /webhook/api/v1/eventos]
  M -->|200 ou 202 com recebido = true| E[entregue: o corpo sai e a Central mostra avisada]
  M -->|400 ou 409, com o erro do contrato| R[erro: aviso na Central, sem dado pessoal]
  M -->|o resto, ou sem o recebido nem o erro| P[de novo: 1, 2, 4... min até 1 h; do 3º dia, 6 h; avisa na 5ª falha]
  P -->|7 dias ou 100 tentativas| D[desistiu: aviso na Central]
```

| Tipo | Quando entra | `ref_externa` |
|---|---|---|
| `ficha.iniciada` | o lead novo do contratar (o passo do contato) | `cliente_id` |
| `ficha.concluida` | a `data_aceite` preenchida (o aceite dos Termos) | `cliente_id` |
| `mini_teste.concluido` | a 5ª mensagem (na hora), ou 30 minutos depois da última com pelo menos 1 (até 12 horas depois de começar); nunca de quem já criou a conta (`rx_maria_tem_conta`; `sql/247`, DEC-440) | o id do teste |
| `formulario.enviado` | o pedido de demonstração gravado | o id do pedido |
| `chat.iniciado` | o pedido do chat da Maria gravado com a rota `maria` (45, `sql/125`); na `maria_eventos` desde o `sql/144` (DEC-291, o último PR, depois de a Maria ler a base legal), com a base legal do pedido do titular no `consentimento`; a `origem.canal` é `suporte` quando o pedido veio do "Fale com o suporte" (o `?suporte=1`, `sql/188`, DEC-344) e `chat` nos outros | o código `CHAT-NNN` |
| `onboarding.parado` | o 25 marca a implantação parada (`parado_aviso`), só antes do go-live (`sql/135`, DEC-279); a conta sem WhatsApp conectado (`rx_retomada_maria_conectar`, `sql/153`); na `maria_eventos` e com a `retomada_maria_conectar` ligada desde o `sql/191` (DEC-348) | `cliente_id` |
| `teste.acabando` | o 25 grava o aviso do fim do teste (`trial_aviso`); ligado no `sql/251` (DEC-449), como a queda, a volta e o go-live | `cliente_id` |
| `whatsapp.caiu`, `whatsapp.voltou` | a vigia do 23 marca a queda real da clínica (a mesma do e-mail a ela) e a volta depois dela | `cliente_id` |
| `cliente.golive` | o 23 grava a `data_golive`; leva também a hora, no `conectado_em` (`sql/248`, DEC-441) | `cliente_id` |
| `cliente.pagou` | o primeiro pagamento (`asaas_ultimo_pagamento` ou o Pix combinado, `pagamento_fora_asaas`), uma vez, com o `pago_em` e o plano, sem valor (`sql/248`, DEC-441); na `maria_eventos` desde o `sql/249` (DEC-447), só para a Maria parar | `cliente_id` |
| `cliente.cancelamento` | a exclusão da conta confirmada pelo painel (`conta_exclusoes`), com o `em_teste` de quem estava no teste grátis, ou contratou e saiu sem ir ao ar nem pagar (`sql/287`); na `maria_eventos` desde o `sql/256` (DEC-455). De quem nunca pagou leva também, em `dados`, `saida`, `saiu_em`, `chegou_ate`, `criou_em`, `origem`, `origem_detalhe`, `aceitou_whatsapp`, `lead`, `avisar_jean` e `pode_perguntar` (`rx_saida_dados`, `sql/287`, DEC-504). Quem avisa o Jean é ela, e a resposta diz `jean_avisado: true` (primeiro nível do JSON); sem o campo, ou com 5 minutos na fila, é o 44 (`rx_saida_avisos`). O teste que acabou só vai com a `maria_teste_acabou` em SIM; o contrato é o `maria.v1.json` 1.6.0 dela | `cliente_id` |
| `cliente.parou` | uma vez por dia, no lote do 44 (`rx_maria_parados`): a clínica contratada, que não pediu para sair, ao chegar a 14 dias sem mensagens, sem contar o feriado e as férias da agenda, e só depois da data em `44_parados`, `desde`; na `maria_eventos` desde o `sql/256` (DEC-455) | `cliente_id` |
| `cobranca.atrasada` | o e-mail do aviso de atraso saiu (a `rx_email_gravar`, no 33, chama a `rx_maria_cobranca_atrasada`; `sql/261`, DEC-462), com os dias, o vencimento e o link do Asaas, um por cobrança; na `maria_eventos` desde o `sql/256` (DEC-455) | `cliente_id` |

- **O lead novo vai sempre com a chave (DEC-261, `sql/123`):** com a `maria_url` e a `maria_eventos_chave` na
  `config_segredos`, a `ficha.iniciada`, o `mini_teste.concluido` e o `formulario.enviado` entram na fila sem depender
  da `maria_eventos`; sem elas, segue a lista e nada sai. A `maria_eventos` (central_config) vale só para a `ficha.concluida`
  e os tipos futuros (vazia = não entram). Desde o PR 12 (DEC-260), ela tem os 4 tipos: a `ficha.concluida` entra; o
  `chat.iniciado` entrou no `sql/144` (DEC-291), depois de o Jean ligar o touch point `rxsync.chat` na Maria e de a Maria
  ler a base legal (a ordem do Merge da DEC-291).
- Um evento por tipo e código; a clínica interna não entra; o aviso nunca derruba a gravação (falhou, fica só o aviso
  no registro do Postgres).
- O 44 não guarda execuções (o corpo tem nome, telefone e e-mail). O corpo sai assim que termina; a linha, 30 dias depois.
- **O chat da Maria (DEC-266, `sql/125`):** o tipo `chat.iniciado` (a `ref_externa` é o código `CHAT-NNN`) segue a
  `maria_eventos`; nasceu fora dela e entrou no `sql/144` (DEC-291). O `consentimento` dele leva `whatsapp: true`,
  `base_legal: pedido_do_titular` (LGPD art. 7º, V, sem caixa), o `texto_versao` `pedido-chat-2026-12-v1` (a frase "Vamos
  continuar pelo WhatsApp.") e o `marcado_em` na hora do pedido; os pedidos de antes, com a caixa, seguem como eram. Entregue, a dúvida e o nome saem do pedido do chat na hora. Não entregue em 10
  minutos, o 44 avisa Vendas uma vez (`rx_chat_atrasados`), com a dúvida e sem o contato.
- **"Maria: avisada" só com o evento gravado por ela (DEC-438, `sql/246`):** a linha do tempo do lead diz "avisada" na
  hora da confirmação; antes, "Maria: não recebeu (na fila)" ou "(tentando de novo, 3 tentativas, código 500)"; no fim,
  "(não avisada, código 500)". O evento que perdeu a razão de ser enquanto esperava (o cadastro parado de quem concluiu,
  a clínica parada que foi ao ar ou saiu, pela mesma regra que cria o aviso e em toda tentativa (`sql/252`, DEC-450), a queda do WhatsApp que voltou, o mini teste de quem criou a conta) fica como `venceu` e não vai.
- **O chat fora do ar pela fila parada (DEC-293, `sql/145`):** a janela mostra o formulário de contato quando, entre os
  `chat.iniciado` pendentes criados nas últimas 2 horas, 2 ou mais esperam há mais de 10 minutos ou 1 há mais de 30 (os
  mais velhos não contam). Enquanto isso durar, o ramo "Ler a queda do chat" → "Notificar (chat fora do ar)" do 44 avisa
  Alertas uma vez por hora, com o e-mail de emergência uma vez em 24 horas (DEC-520) (`rx_chat_queda_aviso`, a hora em
  `estado_workflows`, `44_chat_queda`; na Central, o tipo `chat_fora`, "Chat do site fora do ar", DEC-294), só com
  quantos pedidos esperam e há quanto tempo; desligado de propósito (o
  `chat.iniciado` fora da lista, a URL ou a chave faltando), nada avisa.
- **As clínicas clientes (DEC-279, `sql/135`, o PR 17 do plano da Maria):** os 8 tipos das clínicas (9 com o `cliente.pagou`, `sql/248`) nasceram fora da
  `maria_eventos` e ligaram um a um, por SQL (o primeiro, o `onboarding.parado`, no `sql/191`, DEC-348); hoje, todos ligados. A pessoa é sempre o responsável pela conta (o WhatsApp do dono, senão o
  telefone do cadastro), nunca o número da assistente (pelo DDD e pelos 8 últimos dígitos, `sql/250`, DEC-448) nem um paciente; a clínica interna e quem saiu da Maria (DEC-278)
  não entram. Um aviso por ocorrência (a coluna `ocorrencia`: a data, o começo da queda ou o número do pedido de
  cancelamento). A clínica sem outro WhatsApp além do da assistente (a conta que conecta o mesmo número
  do cadastro, com o do dono vazio) não gera o `onboarding.parado`, o `cliente.parou` nem a `cobranca.atrasada`; os outros vão só com o
  código, sem telefone, nome, e-mail nem clínica (DEC-441). O `motivo_escolhido` do cancelamento vai vazio até o painel perguntar o motivo.

## 45: o chat da Maria (sql/125, DEC-266; sem a caixa no sql/143 e ligado no sql/144, DEC-291)

O desenho está em [`docs/front/chat-maria.md`](../front/chat-maria.md). O navegador nunca chama a Maria: a conversa é
no WhatsApp, e o site só entrega o pedido.

```mermaid
flowchart LR
  J[janela do chat] -->|estado, ao abrir| E{rx_chat_estado}
  E -->|maria: true| JM[a janela: a dúvida, o nome e o WhatsApp]
  E -->|maria: false, ou 5 s sem resposta| JR[Abrir o formulário de contato]
  JR --> F41[o formulário de demonstração da página inicial, o 41]
  JM -->|enviar| G[rx_chat_pedido_gravar]
  G -->|rota maria| F[(maria_saida: chat.iniciado)] -->|44| M[Maria, no WhatsApp]
  G -->|rota equipe| V[Central › Avisos, Vendas, com a dúvida] --> EM[e-mail ao Jean, sem dado pessoal]
  G --> L[Central › Leads: o pedido do chat, h-CHAT-NNN]
```

| Passo | O que confere | Resposta ao site |
|---|---|---|
| Origem | o cabeçalho `x-rxsync-origem` | 403 `origem` |
| Campo-isca (`website`, escondido) | preenchido = robô: nada é gravado nem avisado | 200, como se tivesse ido |
| A base legal (DEC-291, `sql/143`) | sem caixa: grava o pedido do titular (LGPD art. 7º, V) e a frase "Vamos continuar pelo WhatsApp.", a do servidor; o `aceite_whatsapp` da página antiga é ignorado | — |
| Os campos | o nome até 80 letras, o WhatsApp com DDD (10 ou 11 números, sem o 55), a dúvida até 1.000, a página do site | 400 `campos` |
| O limite (Q-CM-5) | até 3 pedidos por WhatsApp por hora, sem guardar o IP | 429 `limite` |
| O teto geral (DEC-268, `sql/126`) | até 30 pedidos do chat por hora, somando todos; o primeiro barrado de cada hora avisa o Jean (DEC-269, `sql/127`: Central › Avisos em Alertas, o aparelho e o e-mail, pelo 02; não vai à Maria) | 503 `ocupado` ("Não consegui enviar. Chegaram muitos pedidos agora. Espere alguns minutos e toque em \"Tentar de novo\"") |
| Gravou | o código, a rota (`maria` ou `equipe`) e os 4 últimos números do WhatsApp | 200 `{ok, rota, final}` |
| O banco fora | nada foi gravado | 503 `falha` ("Não consegui enviar") |

- **A rota:** `maria` com o `chat.iniciado` na `maria_eventos`, a URL e a chave da Maria e a fila andando (desde o
  `sql/145`, DEC-293: fora só com 2 `chat.iniciado` pendentes há mais de 10 minutos ou 1 há mais de 30, entre os das
  últimas 2 horas); senão, `equipe`. A `rx_chat_estado` devolve também o motivo (`no_ar`, `desligado`, `sem_maria` ou
  `fila_parada`), só para o servidor: o 45 responde ao site só o `maria`. Se o evento não entrar na fila, o pedido vai à equipe. Nada disso
  olha qual IA a Maria usa: a Maria na IA de reserva continua recebendo e não é "fora do ar" (DEC-291). A rota
  `equipe` com a janela aberta só acontece quando o estado muda entre abrir e enviar: o pedido é gravado e a janela diz
  que a equipe responde no WhatsApp; ao abrir já fora do ar, a janela leva ao formulário de contato e nada passa pelo 45.
- **Os prazos (Q-CM-4, Política v28):** a dúvida e o nome saem quando a Maria recebe (na reserva, em 30 dias); a linha,
  com o telefone e a base legal (nos pedidos de antes, a prova da caixa), em 6 meses (`rx_limpeza_prazos`, o 03).
- O 45 não guarda execuções (o corpo tem o nome, o telefone e a dúvida).

## 46: a pessoa que saiu da Maria (sql/134, DEC-278)

A Maria avisa quando a pessoa responde "pare" ou o Jean manda esquecê-la (o `pessoa.saiu`, seção 3.16 do
`docs/fluxo/negocios.md` do marialuisa-sistema). A RXSync para de mandar à Maria os avisos dessa pessoa e, com o CRM ligado
(`crm_maria`, DEC-486), apaga o que ela deixou até a hora da saída. Quem tem contrato segue as regras dele.

```mermaid
flowchart LR
  M[Maria: pare ou esquecer] -->|POST /maria/saida, x-ml-chave| W[46]
  W --> F{rx_maria_pessoa_saiu}
  F -->|sem a chave no banco| D[503: desligado]
  F -->|chave, campos, tipo, repetido| E[401, 400, 403, 409, 429 ou 200 duplicado]
  F -->|certo| A[202]
  A --> B[(maria_bloqueados: o código e o código do telefone)]
  A --> Q[(maria_saida: o que ia à pessoa desiste)]
  A --> X{É de antes do ocorrido_em?}
  X -->|sim, ou sem prova| Y[sai: as fontes do site, o lead e as anotações]
  X -->|não: a pessoa voltou| Z[fica, só com o dono]
  B -.->|gatilho| N[aviso novo dela não entra na fila]
```

| Resposta | Quando |
|---|---|
| 202 `{recebido, evento_id, duplicado: false}` | o aviso certo (também o código que a RXSync não conhece, que não muda nada) |
| 200 `{…, duplicado: true}` | o mesmo `evento_id` com o mesmo conteúdo |
| 400 `{erro: "campo", campo}` | campo faltando, a mais ou fora do formato (o corpo tem exatamente `versao`, `evento_id`, `tipo`, `ocorrido_em`, `ref_externa`, `pessoa.telefone_hmac` e `dados.motivo`) |
| 401 `{erro: "chave"}` | a chave não bate com o SHA-256 guardado |
| 403 `{erro: "tipo_nao_permitido"}` | outro tipo que não `pessoa.saiu` |
| 409 `{erro: "evento_id_repetido"}` | o mesmo `evento_id` com outro conteúdo |
| 429 `{erro: "limite", tente_depois_min: 1}` | mais de 60 avisos num minuto |
| 503 | desligado (sem o SHA-256 da chave) ou o banco fora: a Maria tenta de novo |

- **Ligar:** o Jean roda `SELECT rx_maria_saida_chave_nova();` no terminal do Postgres; a chave aparece uma vez e vai à
  credencial do n8n da Maria (Header Auth, cabeçalho `x-ml-chave`); o banco guarda só o SHA-256. Rodar de novo troca a
  chave. Desligar: apagar a linha `maria_saida_chave_sha256` da `config_segredos`.
- **O aviso atrasado** (a Maria reenvia por até 7 dias; `sql/307`, DEC-530) dá o mesmo resultado do que chega na hora: sai o que é de até 2 minutos depois do
  `ocorrido_em`; o pedido, o chat, o teste, o cadastro ou o contrato de depois fica, num lead só do dono, e o telefone segue bloqueado para a Maria. A hora
  com mais de 8 dias (relógio quebrado) vale como 8 dias atrás. O nome, o e-mail e o WhatsApp do pedido de código (`conta_codigos`) de quem não criou a conta saem junto.
- O 46 não guarda execuções. O telefone e o HMAC não são guardados; só o código do telefone (HMAC-SHA256 com o segredo `maria_bloqueio_segredo`, gerado no banco), na `maria_bloqueados`. O que ia à Maria sobre a pessoa sai da fila no estado `saiu`.

## 49: o estado para a Maria (sql/225, DEC-410)

A Maria pergunta o estado de **uma** clínica ou de **um** lead que ela já conhece, antes de agir (por exemplo, não
mandar o `teste.acabando` a quem já contratou, não falar de cobrança a quem já pagou). Só leitura, uma lista fixa de
campos; a resposta é dado para a Maria decidir, nunca ordem. O plano:
[`planos/2026-12-16-api-da-rxsync-para-a-maria.md`](../planos/2026-12-16-api-da-rxsync-para-a-maria.md).

```mermaid
flowchart LR
  M[Maria: vai agir sobre uma clínica ou um lead] -->|POST /maria/estado, x-ml-chave de leitura| W[49]
  W --> F{rx_maria_estado_pedido}
  F -->|maria_estado vazia, sem a chave de leitura ou igual à de escrita| D[503: desligado]
  F -->|chave errada ou a de escrita| K[401, sem registro]
  F -->|corpo além de tipo e ref, marca, limite| E[400 ou 429]
  F --> L[rx_maria_estado: só SELECT, campos fixos]
  L -->|não passou pela maria_saida, pediu para parar, interna ou não existe| N[404 igual]
  L -->|conhece| R[200: relação, etapa em código, etapa, plano, WhatsApp, cobrança...]
  R --> G[(maria_estado_registro: hora, tipo, código, resultado; 90 dias)]
  N --> G
```

O contrato das portas da Maria (com o 42 e o 43): [`api/rxsync-maria.v1.json`](../api/rxsync-maria.v1.json) (DEC-464).

Quem é cliente e em que etapa está (`sql/260`, DEC-463), em código que não muda com o nome da tela:

| `relacao` | `etapa_codigo` | Quando |
|---|---|---|
| `cliente` | `em_dia`, `atrasada`, `suspensa`, `pausada`, `congelada`, `saindo` | já teve uma mensalidade confirmada e o contrato vale (`rx_relacao`) |
| `lead` | `chegou` | chegou sozinha e ainda não respondeu a ninguém |
| `lead` | `conversa` | respondeu à Maria, ou o Jean marcou a conversa |
| `lead` | `teste` | teste grátis, também o encerrado há até 15 dias |
| `lead` | `fechando` | escolheu o plano ou tem a cobrança criada, e nenhuma mensalidade confirmada |
| `lead` | `perdido` | encerrado, sem interesse, cancelou ou saiu |

E o `agenda_volta_em` (`sql/278`, DEC-489): o primeiro dia de atendimento, quando a clínica (ou a do lead com conta) está fechada por recesso,
férias ou feriado; vazio quando atende hoje, na folga de toda semana e sem agenda. A Maria espera esse dia para o retorno e o check-in.

| Resposta | Quando |
|---|---|
| 200 (clínica) `{tipo, ref, etapa, plano, teste_fim, whatsapp_conectado, whatsapp_desde, no_ar_desde, cobranca, cobranca_dias_atraso, cancelamento_pedido, cancelamento_em, ultima_mensagem_ha_dias, consultado_em}` | a clínica que a Maria conhece; a etapa é Em teste, Aguardando dados, Em implantação, No ar, Suspensa, Congelada, Teste encerrado, Cancelada ou Dados apagados (esta só com a etapa); a cobrança, `em_dia`, `atrasada` (com os dias, contados do aviso de atraso do 31) ou `sem_cobranca`, nunca o valor nem o link |
| 200 (lead) `{tipo, ref, etapa, maria_ultimo, maria_ultimo_em, tem_conta, parou, consultado_em}` | o lead que a Maria conhece; a etapa é a do funil da Central (DEC-407) |
| 400 `{erro: "campo", campo}` | o corpo não é `{tipo, ref}` (`marca` ou outro campo, o tipo fora de `clinica` e `lead`, o `ref` vazio, mais de 2 KB) |
| 401 `{erro: "chave"}` | a chave não bate com o SHA-256 da chave de leitura (a de escrita, do 46 e do 48, também recebe 401) |
| 404 `{erro: "desconhecido"}` | o código não passou pela `maria_saida`, a pessoa pediu para parar, a clínica não conta nos totais (a interna) ou não existe: o mesmo 404 |
| 429 `{erro: "limite", tente_depois_s}` | mais de 60 num minuto, ou o mesmo código 2 vezes em 10 segundos (contados sob duas travas do banco, a do limite geral e a do código, `sql/228`, DEC-415: duas chamadas ao mesmo tempo não passam juntas) |
| 503 | desligado ou o banco fora: a Maria segue sem a consulta |

- **Ligado desde o `sql/227` (DEC-413, 16/12/2026):** a chave `maria_estado` da `central_config` nasceu vazia e ligou por SQL num PR, depois da chave de
  leitura criada (`SELECT rx_maria_estado_chave_nova();` no terminal do Postgres, que a mostra uma vez; o banco guarda só o
  SHA-256) e do lado da Maria pronto (o touch point `rxsync.estado`, desligado, no `marialuisa-sistema`). Rodar de novo
  troca a chave. Desligar: a chave vazia de novo, num PR.
- Nunca sai: dado de paciente, nome, telefone, e-mail, documento, endereço, texto de conversa, token, chave, valor em
  dinheiro. O 49 não guarda execuções; o registro não guarda a resposta e sai em 90 dias (03).
- A chave de leitura não grava: o 46 e o 48 só conferem a chave de escrita (`maria_saida_chave_sha256`).

## 48: o lead atualizado pela Maria (sql/182, DEC-341)

A Maria conta o que fez com cada lead que a RXSync mandou a ela (o `lead.atualizado`, Q-LD-2 da DEC-264), e a Central
mostra no lead. Só o estado e a hora; nada da conversa.

```mermaid
flowchart LR
  M[Maria: escreveu, a pessoa respondeu,<br/>pediu o link, criou o teste, sem interesse] -->|POST /maria/lead, x-ml-chave| W[48]
  W --> F{rx_maria_lead_atualizado}
  F -->|maria_lead_atualizado vazia ou sem a chave; ligada desde o sql/185| D[503: desligado]
  F -->|chave, campos, tipo, repetido, limite| E[401, 400, 403, 409, 429 ou 200 duplicado]
  F -->|código que a RXSync não conhece| N[404]
  F -->|certo| A[202]
  A --> T[(maria_lead_eventos: o estado, a hora, o código)]
  A --> K[(leads_marcas: Em conversa, ou encerrado Não quis)]
  T -.-> C[Central › Leads: no item, no lead e na linha do tempo]
```

| Resposta | Quando |
|---|---|
| 202 `{recebido, evento_id, duplicado: false}` | o evento certo de um lead que a RXSync conhece |
| 200 `{…, duplicado: true}` | o mesmo `evento_id` com o mesmo conteúdo |
| 400 `{erro: "campo", campo}` | campo faltando, a mais ou fora do formato (o corpo tem exatamente `versao`, `evento_id`, `tipo`, `ocorrido_em`, `ref_externa` e `dados.estado`; a data no futuro também) |
| 401 `{erro: "chave"}` | a chave não bate com o SHA-256 guardado |
| 403 `{erro: "tipo_nao_permitido"}` | outro tipo que não `lead.atualizado` |
| 404 `{erro: "lead_desconhecido"}` | o código não é de nenhum lead da RXSync (ou o lead já saiu no prazo da Política) |
| 409 `{erro: "evento_id_repetido"}` | o mesmo `evento_id` com outro conteúdo |
| 429 `{erro: "limite", tente_depois_min: 1}` | mais de 120 eventos num minuto |
| 503 | desligado ou o banco fora: a Maria tenta de novo |

- **Ligado:** o `sql/185` (11/12/2026) pôs `SIM` na `maria_lead_atualizado`, depois do PR da Maria
  (marialuisa-sistema#223); os eventos chegam quando o Jean liga o envio pela Maria ("liga rxsync.lead"). A chave é a
  do 46 (`rx_maria_saida_chave_nova()`, já gerada quando o 46 ligou). Desligar: a chave vazia de novo, num PR.
- A Política v37 (11/12/2026, `sql/183`) diz o que chega e o prazo: entrou antes do SQL que liga a entrada.
- O 48 não guarda execuções. A linha da `maria_lead_eventos` sai em 90 dias; a marca da Maria segue as marcas do Jean
  (12 meses, ou quando o lead some).

## 47: a retomada do cadastro (sql/153 e sql/305, DEC-303 e DEC-528)

Quem parou o cadastro no meio é com a Maria, pelo WhatsApp. O e-mail que o 47 mandaria nunca foi ligado e saiu, com a página e o webhook do "não quero receber" (DEC-528).

```mermaid
flowchart LR
  T[de 15 em 15 minutos] --> A{rx_retomada_maria_conectar}
  A -->|conta criada, sem o WhatsApp conectado| F[(maria_saida: onboarding.parado)] -->|o 44 entrega| M[Maria]
```

- **A conta sem WhatsApp:** com a chave `retomada_maria_conectar` (ligada no `sql/191`, DEC-348), o `onboarding.parado` (a etapa `conectar_whatsapp`,
  com o nome, o WhatsApp e o e-mail do responsável, o contrato do `sql/135`) vai à fila da Maria, uma vez por conta,
  entre 1 hora e 5 dias depois do aceite; o 44 entrega.
- **Quem disse "pare" à Maria** está na `maria_bloqueados` e não vai a ela de novo.
- **Quem parou antes da conta e não deixou WhatsApp** não recebe lembrete. O cadastro parado sai 12 meses depois da última mudança
  (`rx_cadastro_parado_doze_meses`), como a Política v47 diz (DEC-539).
- O 47 não manda e-mail, não pergunta nada à Maria e não guarda execuções.

## Visual e identidade (DEC-156, entrega 4 do novo front)

- **Visual:** todas as páginas públicas usam o Âncora: `assets/ancora/tokens.css` (cores e tamanhos) antes do estilo da
  página e `assets/ancora/site.css` (a ponte das classes antigas para o Âncora) depois. A página inicial carrega só o
  `tokens.css` (sem o `site.css` e sem o `fontes.css`), e o estilo dela usa só as variáveis do Âncora, sem paleta própria
  (refino visual, etapa 1, DEC-367). Desde a DEC-497, o `assets/ancora/institucional.css` traz os títulos grandes, o verde
  profundo, a janela do produto, o topo e o rodapé, iguais na inicial, nos guias, em Preços, na página do painel, na Política e no
  `/termos/` (as versões numeradas dos Termos não mudam); a inicial leva a cópia dele e do `inicio.css` dentro dela
  (`scripts/montar/inicio_estilo.mjs`). Desde a DEC-499, o aviso de cookies é um cartão pequeno, com os dois botões
  iguais (no celular e no iPad em pé, nas páginas com a abertura, só depois de a pessoa descer 200 px); o botão e o balão do chat não aparecem com a
  abertura na tela e não existem abaixo de 1024 px: lá, o chat abre pelo "Falar no chat", no menu do topo ou no fim do `contratar.html`.
  O rodapé é branco e, no computador, reserva 104 px embaixo para o botão do chat. As peças comuns (seção, botão, dobra, planos e
  comparação) moram no `assets/ancora/pecas.css`, o mesmo na inicial, em Preços e na página do painel. O painel da clínica e a Central têm as deles no
  `assets/ancora/paineis.css` (DEC-510). Números de largura fixa só onde o número alinha ou muda na tela. Desde a etapa 2 (DEC-367), as
  outras páginas também: Preços, o Painel da clínica e a página do anúncio com o título no display do Âncora (34 a 48
  px) e o preço em 32 px; a Política e os Termos (a v16 e o `/termos/`) com o estilo da página só nos tokens, sem as
  regras sem uso; a moldura de celular e o aviso de cookies (`assets/css/consentimento.css`) sem nenhuma cor, tamanho,
  canto ou sombra à mão (o aviso com a sombra de janela e o botão do chat com a de flutuante; o texto, os botões e o
  consentimento iguais). O `verificar_site.mjs` trava cor à mão na moldura e no aviso. Desde a etapa 4 (DEC-367), as
  páginas de uso (`conta-excluir.html` e `teste.html`) também: o `tokens.css` no lugar do
  `fontes.css` e o `<style>` só com as variáveis do Âncora, sem a paleta própria (o `verificar_site.mjs` trava cor,
  tamanho de letra e canto à mão nelas); o desenho de pontos do fundo do topo da página inicial pega as cores do
  `tokens.css` (`--borda` e `--primaria`), sem cor escrita no script. Os Termos antigos (v1 a v15) e o CSS do Tailwind
  que eles e a Política usam (`privacidade.css` e `termos-2026-10-v1` a `v3.css`) ficam: cada versão numerada é citada
  pelo contrato da clínica que a aceitou. Branco predominante, sem área escura grande, sem degradê nem sombra de cartão, a marca
  (petróleo) só no botão principal, no link e no selecionado, o verde só para "deu certo", só a Inter (a Figtree saiu,
  DEC-367), títulos de uma cor só. O texto da Política e dos Termos não mudou (só o visual da Política, da v7 e da v16,
  sem versão nova).
- **O conferidor de SEO e de velocidade (DEC-367):** o `scripts/conferir/seo.mjs` do `rxsync-website` guarda, por página, o título, a
  descrição, o canonical, o robots, as tags Open Graph, os dados estruturados, os títulos h1 a h3, as marcas
  `data-origem`, `data-teste` e `data-cta`, as chamadas do gtag (o Analytics e o Ads) e cada imagem (largura, altura e
  texto alternativo), mais o peso de cada página, no `scripts/dados/seo_referencia.json`; o `verificar_site.mjs` e a Action
  "SEO e velocidade" recusam o PR que mudar qualquer um deles sem gravar a referência de propósito
  (`node scripts/conferir/seo.mjs --gravar`), a imagem sem medida ou sem `alt` e a página que crescer mais de 5% (ou 10 KB). A
  mesma Action mede o LCP e o CLS das páginas principais, antes (a base do PR) e depois, a 390 e 1024 px (mediana de 3;
  recusa o que piorar além da margem, 25% e 300 ms no LCP e 0,02 no CLS, e passar do limite "bom" da web.dev, 2,5 s e
  0,1, e o CLS que subir mais de 0,05 em qualquer caso) e põe as capturas de antes e depois, a 390, 820 e
  1024 px, no artefato do PR. Só roda quando o PR mexe no site.
- **Molde F:** o `onboarding.html` (7 etapas) tem "Passo N de M" e "‹ Voltar" no alto, "Continuar" fixo embaixo no
  celular e termina em "Confira suas respostas", com "Alterar" que volta ao passo. O `contratar.html` tinha 5 passos;
  desde a DEC-285, são 2 (o D1, criar a conta, e o D2, o código), no mesmo molde.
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
- **Aviso IndexNow (`rxsync` #309):** depois do Merge que muda página pública, a Action "Avisar o IndexNow"
  (`indexnow.yml`, `scripts/montar/indexnow.mjs`) conta ao Bing e aos outros buscadores do protocolo quais endereços são novos
  ou mudaram; o Google não usa. Só vai endereço do `sitemap.xml` sem `noindex` (nunca o painel, a Central, a contratação,
  a conexão nem o teste). Ela espera o GitHub Pages publicar, manda só o que responde 200 e não fica vermelha se falhar
  (o motivo fica no registro). "Run workflow" manda o sitemap inteiro. A chave é pública pela regra do protocolo (um
  `.txt` na raiz do site); sai só endereço de página, nenhum dado de pessoa.

### Entrega 5: a Central (a demonstração por link desta entrega saiu na DEC-214)

- **Central (`central/`):** visual claro do Âncora, com os nomes do painel (detalhes em `central-design.md`); `theme-color`
  e manifest brancos, os ícones de `assets/icones/`; a Figtree e a pasta `central/fontes/` saíram.
- **Logo dos e-mails:** `assets/email/rxsync-email.png` (96 px, fundo branco), usado por todos os e-mails (ver
  `clientes.md`, "E-mails no visual novo"). O PR do site entra antes do PR dos e-mails.
- **Conferência:** o `verificar_site.mjs` acrescenta a Central à identidade; o `site_identidade.mjs` a abre e confere
  que os ícones carregam, sem bloqueio.

### Página inicial pela P7 (26/10/2026)

Conferida contra a P7, a P8, a P9 e a P6 no celular (relatório em
[`docs/auditorias/2026-10-26-landing-page.md`](../auditorias/2026-10-26-landing-page.md)).

- **Primeira tela:** uma chamada só ("Testar 7 dias grátis, sem cartão") e o link para pedir uma demonstração; o "Começar
  grátis" do alto só aparece no celular depois que o botão do título sai da tela. Desde a DEC-174 (31/10/2026), o celular
  ilustrativo aparece também no celular, abaixo dos botões. O aviso de cookies (`assets/css/consentimento.css`, o site todo) é mais baixo no celular, com o mesmo texto.
- **Ordem:** topo, faixa de confiança (24 h, passagem para a equipe, LGPD, só o administrativo), teste da assistente,
  calculadora (com os 2 números do problema dentro, desde a DEC-198; `#problema` e `#dores` ficam como marcadores), como
  funciona, o que ela faz, o painel da clínica (`#gestao`, antes "Para você"; DEC-201), segurança, planos, dúvidas e a chamada final. "Sua equipe no controle" saiu na DEC-198
  (os cartões foram para "O que ela faz": "A equipe assume quando quiser" e "Sua agenda ou a nossa"). Os depoimentos saíram da página; o molde está em [front/depoimentos.md](../front/depoimentos.md) (DEC-167: quando houver, sóbrios, sobre agenda e tempo da equipe, sem resultado clínico, com autorização por escrito, primeiro de secretária ou gestora).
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
  implantação", que não batia com os Termos (isenta, com a recomposição da 4.4).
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
  para 19.868 px no celular; a abertura, de 256 para 254 KB. O print (26 KB; 63 KB em tela 2x) chega ao rolar.
- **Desde a DEC-350 (11/12/2026):** o print único deu lugar a um tour de 4 telas (Hoje, Agenda, Pacientes e Resultados;
  as fotos são do `scripts/fotos/site_prints.mjs` desde a DEC-497). Abre em Hoje, com "Precisa de você" no
  alto; as abas (`role="tab"`, setas do teclado) ficam acima da tela; cada painel (`role="tabpanel"`, `tabindex="0"`) tem
  a frase dele na legenda; só a tela escolhida fica à mostra e por isso só ela carrega. Sem JavaScript, as abas somem e as
  4 telas ficam empilhadas. O clique numa aba manda o `tour_painel` (só depois do "Aceitar"). O estilo fica no
  `assets/css/inicio.css` (copiado para dentro da página, DEC-497) e o script no `assets/inicio-tour.js`.

### As imagens da página inicial (DEC-350, no visual da DEC-497)

O produto é a imagem da página; não há foto de banco. As telas saem do `scripts/fotos/site_prints.mjs` do `rxsync-website` (o próprio painel,
com a "Clínica Bem Estar", inventada), e o `verificar_site.mjs` avisa quando o painel mudar depois delas (`site-prints.json`):
- **Abertura:** a conversa das 23h47 e, embaixo dela, a consulta marcada na agenda, num bloco verde profundo (texto da página, não foto).
- **Como funciona:** só os três passos (a tela do passo 2 saiu, DEC-499).
- **O que faz:** três conversas ("Responde na hora", "Lembra e confirma" e "Chama a equipe"); a lista completa na dobra "Tudo o que ela faz".
- **O painel da clínica:** o tour de 4 telas (acima), nas telas do computador; no celular, nas do celular. Na foto, a linha que ficaria
  cortada na borda não aparece.
- **O lembrete** é o texto que o workflow 11 manda, sem a última frase, e o agradecimento segue a regra do workflow 10 (uma frase
  curta); só os nomes são inventados. O 11 escreve "de" antes de nome de marca (DEC-500), como no exemplo, a "Vila Modelo
  Odontologia". Mudou o texto do lembrete no 11: mude a ilustração também.
- **O resto em dobras (DEC-499):** "Tudo o que ela faz", "O que você controla", "CFM e LGPD em detalhe", "O que inclui", "Comparar os
  planos", "Implantação completa, opcional" e "Condições e limites" são `<details>`, com o texto na página.
- **SEO e GEO:** o title, a description, os dados estruturados, o h1, os 10 h2 e os 33 h3 iguais aos de antes; o texto
  ganhou as frases do tour e as legendas (3.389 → 3.478 palavras); os textos alternativos, de 1 para 7.

### A moldura de celular, os preços e os ícones (04/11/2026, DEC-202)

- **Moldura** (`.moldura`, um componente só, nas proporções do iPhone 18 Pro Max, sem marca): a conversa do topo (360 px;
  320 px no celular, onde a conversa agora cabe inteira a 360, 390 e 430 px) e o print de `#gestao` (260 px; 340 px no
  computador, com o texto mais largo: colunas de 1,15 e 0,85). O "Teste a assistente agora" fica sem moldura.
- **Preços:** "R$" com espaço fixo (`&nbsp;` no texto, `\u00a0` nos scripts) na página inicial, no contratar, na página
  do anúncio e no onboarding; o `verificar_site.mjs` acusa "R$ " com espaço comum (fora a Central e os Termos).
- **Planos:** a caixa da Implantação com 2 itens e uma frase; o rodapé com 4 itens ("Troca de plano e ajustes pelo
  painel"); a nota das mensagens igual à Dúvida "Como as mensagens são contadas?" ("podemos avisar perto do limite e, se passar,
  …").
- **Ícones:** favicon de 32 e 512 com margem, 180 quadrado de fundo inteiro e os novos `rxsync-maskable-192/512.png` nos
  manifests do painel e da Central (`purpose` "any" e "maskable").
- **Desde a DEC-203:** a moldura está no `assets/ancora/moldura.css` (página inicial e `/painel-da-clinica/`), com uma
  escala só: 320 px no celular; de 768 px em diante, até 340 px sem passar da altura da tela menos 80 px (mínimo 320);
  numa coluna estreita, a largura da coluna. Os 8 prints de celular da página do painel ficam na moldura, todos em
  390×844; o print do iPad fica sem moldura. O "R$" com espaço fixo vale também no app do painel.

### Página inicial depois dos testes do Jean (31/10/2026, DEC-174 e DEC-175)

Itens 1 a 12 da #225 (`rxsync` #103):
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
  LT[docs/front/guias.md<br/>lista de trabalho] --> PR[PR no rxsync-website:<br/>guias/_fonte/endereço.md]
  PR --> M[node scripts/montar/guias_montar.mjs]
  MO[guias/_fonte/molde.html<br/>topo, rodapé e 10 peças] --> M
  CSS[assets/ancora/guias.css] -.-> PG
  M --> PG[guias/endereço/index.html]
  M -->|só publicados| SM[sitemap.xml]
  M -->|só com 1 publicado| GI[guias/index.html<br/>página Guias]
  M -->|só com 1 publicado| IX[index.html:<br/>Guias no menu e no rodapé]
  PG -->|chamada| CT[contratar.html] --> W20[20: cadastro]
  V[verificar_site.mjs] -.->|confere| PG
  T[guias_paginas.mjs] -.->|testa| PG
```

- **Fonte:** `guias/_fonte/<endereço>.md` no `rxsync-website`, um arquivo por guia, com o cabeçalho e o texto, que usa as peças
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
  - `chamada` (o teste grátis);
  - `cartao-de-guia` (outro guia publicado).
- **Página de guia:**
  - **no topo:** a assinatura "Equipe RXSync", a data de publicação e a de revisão; o menu inteiro do topo só a partir de
    1280 px, como na página inicial (abaixo disso, o menu ☰), porque em 1024 e 1280 px ele quebrava em duas linhas;
  - **no computador:** o índice à esquerda (os `##` do texto), a leitura de até 680 px e, a partir de 1200 px, o cartão
    "Teste na sua clínica" à direita;
  - **no celular:** uma coluna, o índice recolhido no topo (`<details>`), sem barra fixa embaixo. O menu do topo também
    abre com `<details>`.

  Visual do Âncora: Inter 600 nos títulos (32 e 28 px; no celular, 28 e 24; a Figtree saiu, DEC-367), Inter no texto (18 px, linha de 28),
  a marca só no botão, no link e no selecionado, cartão sem sombra, alvos de 44 px. As medidas de leitura ficam no
  `guias.css`, com nome (`--guia-…`), porque o `tokens.css` também é do painel e da Central; desde a etapa 2 do refino
  (DEC-367), cada tamanho de letra delas aponta para a escala de 8 tamanhos do `tokens.css` (o `verificar_site.mjs`
  trava o que sair dela).
- **Página Guias** (`guias/index.html`): o título, os temas como âncoras (Atendimento, Agenda e faltas, Regras e dados;
  só os que têm guia), os cartões dos guias e a chamada.
- **Cada página leva:**
  - a regra de segurança do `scripts/montar/csp.mjs`;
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
  - a chamada para o teste grátis;
  - o estilo sem cor solta, sem peso acima de 600, sem sombra de cartão nem degradê;
  - "revisado em" com mais de 6 meses vira aviso, sem travar.
- **Testes:**
  - o `scripts/testes/guias_paginas.mjs` (no `testes_tela.mjs`) testa o primeiro guia publicado em 360, 390, 820 e 1280 px, o
    índice e o menu do celular, a tabela (se houver), a chamada e a página Guias e o "Guias" da página
    inicial em 360, 1024 e 1280 px (com os rascunhos tratados como publicados);
  - o `site_celular.mjs` passa por todas as páginas de guia.
- **Um PR por guia.** O mapa só muda aqui quando muda o molde, o montador ou as regras.
- **Fontes dos guias:** antes do texto, cada guia tem a pesquisa de fontes em `docs/front/guias-fontes.md` (o número
  citável, o limite, o que pode e o que não pode afirmar). O guia só usa o que está lá, e termina com a seção "Fontes".
- **Guias publicados (lote 1, 28/10/2026):** `paciente-sem-resposta-whatsapp` e `whatsapp-pessoal-e-da-clinica`
  (Atendimento), `reduzir-faltas-consultorio` e `agendamento-pelo-whatsapp` (Agenda e faltas), `ia-whatsapp-clinica-cfm`
  (Regras e dados) e `mensagens-prontas-recepcao` (Atendimento).
- **Guias do lote 2 (05/12/2026):** `secretaria-virtual`, `paciente-manda-audio` e `escolher-sistema-whatsapp`
  (Atendimento), `calculadora-faltas` e `lista-de-espera-e-encaixe` (Agenda e faltas) e `lgpd-whatsapp-recepcao` (Regras e
  dados). Um PR por guia, em pilha, com `rascunho: sim`; o último PR do lote troca os 6 para `rascunho: não` e os põe no
  sitemap. Os endereços dos guias 7 e 12 ficaram mais curtos que os planejados, para a origem do clique (`guia_<endereço>`,
  30 letras) caber inteira. A calculadora é uma tabela com a conta à mostra, sem JavaScript.
- **Guias do lote 3 (05/12/2026, DEC-281):** `lembrete-de-consulta`, `confirmacao-de-consulta` e `agenda-de-pacientes`
  (Agenda e faltas) e `cfm-whatsapp` (Regras e dados), das buscas do Search Console; um PR por guia, em pilha, com
  `rascunho: sim` (`rxsync` #185 a #188), e o `rxsync` #189 os publicou, com os links do Planalto conferidos.

## Regra de segurança do navegador (CSP) de cada página (PR C da #191, DEC-152)

Toda página publicada tem a regra; o `verificar_site.mjs` recusa página sem ela. A regra mora no `scripts/montar/csp.mjs` do
site (a lista das páginas e o que cada uma pode chamar, com o motivo).

| Página | Além do próprio site, pode chamar | Por quê |
|---|---|---|
| `painel/index.html` (DEC-156) | o n8n; o QR (`data:`); o manifest (`manifest-src 'self'`) | o painel |
| `contratar.html` | o n8n e o Google Analytics (com aceite); desde a DEC-285, sem a BrasilAPI e sem os Termos num quadro (o CEP e o CNPJ passaram ao painel) | criar a conta (o código no e-mail), medição |
| `onboarding.html` e `conectar.html` | nada (sem script; `connect-src 'none'`, desde a DEC-301) | levar ao painel |
| `conta-excluir.html` | o n8n | a confirmação da exclusão |
| `index.html` | o n8n e o Google Analytics (com aceite); sem o Chatwoot e sem estilo livre desde a DEC-288 | o teste ao vivo, o formulário, a medição e o chat da Maria (pelo n8n) |
| `teste.html` | o chat de teste da clínica (`rxsync-chatwoot-7680ea-187-127-49-110.sslip.io`, a caixa "Teste Widget" dela; a única página com o Chatwoot); estilos livres | o chat de teste da clínica (o "Fale com o suporte" segue em `/?suporte=1`, que abre a janela do chat do site desde o passo 16, DEC-288) |
| (no `contratar`, em `precos/` e em `painel-da-clinica/`) | sem o Chatwoot; o chat da Maria pelo n8n que já está no `connect-src` | a janela do chat na própria página (DEC-266); sem atalho para o chat da equipe (DEC-291) |
| `privacidade.html` | nada | estática |
| `termos/2026-10-v7.html` a `termos/2026-12-v14.html` e `termos/` | só o script da própria página (o preenchimento dos dados de quem contrata) | o quadro do contratar anterior (saiu com a DEC-285; o script fica, porque o texto de cada versão não muda) |
| `material/clinica/` | nada (só o estilo, as fontes e as imagens do site) | a apresentação para clínicas |
| `404.html` | nada (só o estilo, as fontes e o ícone do site) | a página "não encontrada" |
| `guias/` (DEC-172) | nada: nenhum script (`script-src 'none'`), só os estilos e as fontes do site; gravada pelo `guias_montar.mjs` | os guias não têm JavaScript |
| `guias/_fonte/molde.html` | nada (`default-src 'none'`) | é só o molde dos guias (a pasta não é publicada) |
| `termos/2026-10-v1..v6.html` | nada; estilos livres | só a regra, sem mexer no texto (comparado letra por letra) |
| `central/fonte/pagina.html` | nada (`default-src 'none'`) | é só a fonte da Central |
| `central/index.html` | a regra própria da Central (DEC-068) | — |

Também no PR C: o `t` do onboarding sai do endereço de origem que vai ao Google Analytics (como o `ref`). A trava
"nenhuma página sem regra" do `verificar_site.mjs` vale para todas as páginas, sem exceção desde a DEC-221 (antes, as 14
páginas da demonstração por link do antigo cliente Enterprise ficavam de fora, na lista `ANTIGA_PAGINAS`). A fonte da Central
(`central/fonte/pagina.html`) precisa da regra `default-src 'none'`, que o `central_montar.mjs` troca pela de verdade.

## Pontos de atenção

Cada ponto leva o rótulo dele: [anotação], [risco aceito, DEC-NNN] ou [pendência, #NN]. As listas do que já saiu (o histórico) não levam rótulo.

**Celular Android (27/10/2026, `rxsync` PR das telas do celular; relatório em `docs/auditorias/2026-10-27-telas-celular.md`):**
- **Página inicial:** num Android de 360 px, o topo saía cortado à direita: o botão "Testar 7 dias grátis, sem cartão" não
  quebrava linha (347 px) e alargava a coluna. Agora o botão quebra linha no celular, com menos espaço interno até 374 px.
- **Letra maior do Android (130%, o mesmo que 277 px):** a escolha Mensal/Anual, a faixa "Em resumo" e o "Começar grátis"
  da barra do topo (que escondia o botão do menu) cabem na tela.
- **Termos v1 a v7:** a tabela larga rola dentro dela e o endereço longo quebra linha, pelas folhas
  `assets/css/termos-2026-10-v*.css` (o texto não muda). A página do 404 também cabe.
- **Claro sempre:** o escurecimento automático do Android (Chrome e Samsung Internet) escurecia todas as páginas, porque
  `color-scheme: light` não impede isso. Agora é `only light`, no `tokens.css`, nas folhas dos
  Termos e num meta das páginas que não carregam o `tokens.css`. O escuro continua só pela escolha da pessoa.
- **Teste novo `scripts/testes/site_celular.mjs`:** as páginas públicas em 360 px não rolam para o lado nem cortam o que passa da
  borda, no Chrome e no Safari.

**PR A da #191 (`rxsync` #78, Merge em 23/10/2026):** o código da prospecção fora do Google Analytics (N-36, código; a prospecção saiu com a DEC-224);
a regra de segurança do navegador (CSP) no painel, a primeira página depois da Central (N-39; o `scripts/montar/csp.mjs` grava a
regra e o `verificar_site.mjs` confere; detalhe no [painel](painel.md)); os testes de tela no GitHub nos PRs do site que mexem em tela, estilo ou
script (e todos uma vez por dia na `main` quando houve Merge, ADR 0016; trabalho "Testes de tela" do `conferir.yml`: 19 testes, com o n8n simulado, N-37), com o `painel_entrada.mjs` esperando
por condição (N-61) e os testes novos da contratação e do painel › Pacientes (N-70); na demonstração por link (que saiu na DEC-214), o
"Abrir Água" passou a abrir a folha depois da troca de aba; README com todas as pastas (N-48), `sitemap.xml` com as datas de 22/10 (N-67) e os
comentários sem número de achado (N-51; o `verificar_site.mjs` recusa). As outras páginas ganharam a CSP no PR C (`rxsync` #79).

**PR 2 da ordem de 22/10/2026 (`rxsync` #76, Merge em 22/10/2026, 20h44):** a Política v18 (DEC-143 e DEC-144), as
telas do painel (pausa, acessos e fim do contrato, ver [painel](painel.md)) e da Central (enviar conversas, histórico do
painel, mini testes e "fora da saúde", ver [central](central.md)), o aviso curto na demonstração do antigo cliente Enterprise, o
tratamento do `ok: false` do registro dela, o Chart.js no próprio site e os textos do W-07 e do W-08. O
`verificar_site.mjs` passa a acusar script de CDN fora da `demo/` e a conferir a versão da Política e as promessas que
saíram dela.

2. **[risco aceito, DEC-160]** **`/email-recebido` fica em modo observar** (DEC-138; a recusa, o J-40, foi abandonada pelo Jean em 26/10/2026,
   DEC-160). O 41 confere a assinatura do Resend no banco (`rx_resend_assinatura`), conta e segue; ele confia no que
   busca no próprio Resend pelo `email_id`. Se o segredo nunca foi colado, chega na Central, 1 vez por dia, o aviso de
   que ele "ainda não foi cadastrado" (anotado na #203 para calar, se incomodar). Desde o #194, o aviso leva só o aviso e o domínio do remetente (N-34,
   DEC-154); as execuções do 41 que dão erro ainda podem guardar o e-mail buscado, pelo prazo do servidor (7 dias, #98).
3. **[risco aceito, DEC-111]** **A sede não bate com o cadastro do CNPJ, e o rodapé não tem rua nem número.** O site, o JSON-LD e a Política dizem
   "Florianópolis/SC"; o cadastro público do CNPJ (consultado em 20/10/2026) diz Canoinhas/SC e não mostra a rua (MEI).
   O Decreto 7.962/2013 (art. 2º) pede endereço físico. Decisão do Jean (20/10/2026, DEC-111): fica "Florianópolis/SC",
   sem rua nem número (risco aceito).
4. ~~**A página inicial é só de saúde, e a abordagem a outros negócios não**~~ (#149): saiu com a prospecção (DEC-224).
5. ~~**Formulário da AVX (DEC-128): dados no aviso.**~~ Saiu do RXSync (DEC-229): o formulário da AVX fala com o n8n dela.
   Os avisos dela que ficaram na Central › Avisos e o assunto AVX saíram no `sql/114` (DEC-229), sem exportar.
6. **[anotação]** **O chat abre numa aba nova na contratação, no onboarding e na conexão do WhatsApp** (`rxsync` #79, DEC-152). Quem
   está no meio de um desses passos vai para a página inicial para conversar; o que já foi digitado fica na aba de
   origem. Nas três páginas, a regra de segurança não deixa o widget do Chatwoot carregar ali.
7. ~~**O e-mail recebido se perde**~~ (01/12/2026): respondido pela DEC-230. O Jean lê os e-mails recebidos direto no
   Resend, inclusive o `contato@` (o canal da Política para os titulares) e os da própria Central ao `jean@`; o 41
   continua só com o aviso de que chegou e-mail, e cada e-mail da Central ao `jean@` também vira um aviso em Suporte. O
   webhook de e-mail recebido segue um só para a conta do Resend (é o limite do plano); do que não é do RXSync, o 41 só avisa
   o que chega nas caixas da AVX (DEC-445) e joga fora o resto. A proposta e o
   MX conferido estão em `docs/planos/2026-12-01-email-recebido.md`.

**Auditoria "pente fino" de 19/10/2026** (cruzamentos de 20, 21 e 22/10/2026, [`docs/auditorias/`](../auditorias/LEIA-ME.md), DEC-118):
o W-07 e o W-08 (#161) e o N-07 (#101, as promessas sem prova na Política) saíram com o `rxsync` #76. O cabeçalho
`x-rxsync-origem` continua só um filtro de robôs simples: os textos deste mapa e da DEC-050 dizem isso.

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-616](../decisoes.md#dec-616) · A Política v50
- [DEC-554](../decisoes.md#dec-554) · O teste ao vivo não confirma horário ocupado e, sem resposta da IA, devolve a mensagem
- [DEC-520](../decisoes.md#dec-520) · O e-mail do lead ao Jean só sem a Maria configurada; o que não chega a ela em 10 minutos vai pelo e-mail de emergência (`sql/298`)
- [DEC-514](../decisoes.md#dec-514) · O site sai do `rxsync-website`; a página do anúncio leva à página inicial; a foto de aparelho com marca saiu
- [DEC-003](../decisoes.md#dec-003) · Mudança no site e no n8n: um PR em cada, n8n primeiro
- [DEC-009](../decisoes.md#dec-009) · A demonstração do Enterprise continua no site público
- [DEC-011](../decisoes.md#dec-011) · Política v8: só o link para os Termos
- [DEC-042](../decisoes.md#dec-042) · Mini teste sem CAPTCHA, com limites
- [DEC-047](../decisoes.md#dec-047) · Como mudar a Política e os Termos
- [DEC-050](../decisoes.md#dec-050) · Datalog da demonstração: temporário e separado
- [DEC-053](../decisoes.md#dec-053) · Central RXSync: o que é, o que fica fora, fases e prazos (pedido de demonstração 180 dias)
- [DEC-061](../decisoes.md#dec-061) · Pedido de demonstração: aviso interno sem dados; o 41 não guarda execuções que dão certo
- [DEC-129](../decisoes.md#dec-129) · Avisos internos com o texto escapado (regra do mensageiro antigo, sem uso desde a DEC-184); o 02 não guarda as execuções que dão certo
- [DEC-062](../decisoes.md#dec-062) · Entrada na Central simplificada: e-mail + senha + código (o código vai ao e-mail de cadastro desde a DEC-186)
- [DEC-063](../decisoes.md#dec-063) · Recursos por clínica: o plano + liberações (rx_recursos); Enterprise não se libera
- [DEC-068](../decisoes.md#dec-068) · Central redesenhada: seções, navegação, sistema de design "Âncora" e CSP
- [DEC-125](../decisoes.md#dec-125) · Demonstração por link (substituída pela DEC-214)
- [DEC-128](../decisoes.md#dec-128) · Formulário do site da AVX pelo workflow 41: só no aviso interno (categoria avx), com os dados, fora do banco (na Central › Avisos desde a DEC-184)
- [DEC-229](../decisoes.md#dec-229) · O formulário da AVX saiu do RXSync: nada no 41 nem no 02; os avisos dela e o assunto AVX saíram da Central no `sql/114` (ADR 0011)
- [DEC-230](../decisoes.md#dec-230) · E-mail recebido: o Jean lê no Resend (inclusive o canal da Política para os titulares); o 41 continua só com o aviso
- [DEC-091](../decisoes.md#dec-091) · Link de pagamento fixo, marcação de "paga" e filtro de não pagas
- [DEC-092](../decisoes.md#dec-092) · Asaas da clínica: link por consulta, chave cifrada, aviso conferido por clínica, separado do 30 e do 31
- [DEC-093](../decisoes.md#dec-093) · Importação da agenda por planilha, no molde da DEC-040
- [DEC-089](../decisoes.md#dec-089) · Demonstração: Pacote V1 pós-reunião na página do escopo, sem mudar o escopo
- [DEC-090](../decisoes.md#dec-090) · Demonstração do antigo cliente Enterprise: nome antigo cliente Enterprise e identidade visual dele
- [DEC-094](../decisoes.md#dec-094) · Link de conexão do WhatsApp com prazo; limite no "reenviar" do painel
- [DEC-097](../decisoes.md#dec-097) · Entrada do painel com e-mail e senha; o link antigo para quando a clínica cria a senha
- [DEC-101](../decisoes.md#dec-101) · Sem checagem pública de e-mail na contratação
- [DEC-111](../decisoes.md#dec-111) · Página inicial só com promessas que têm prova (auditoria de 20/10/2026)
- [DEC-112](../decisoes.md#dec-112) · Google Analytics e chat do site só depois do aceite
- [DEC-113](../decisoes.md#dec-113) · Termos v6 e Política v15: equipe no mesmo número, aceite no painel e Google Analytics com aceite
- [DEC-114](../decisoes.md#dec-114) · Exclusão da conta pelo painel: link por e-mail, confirmação, limites, prova e "Baixar meus dados"
- [DEC-117](../decisoes.md#dec-117) · Site: SEO, fonte no próprio site, página inicial nova, cartões dos planos (#78) e Política v16
- [DEC-134](../decisoes.md#dec-134) · Dados pessoais fora do aviso interno e os prazos que faltavam
- [DEC-135](../decisoes.md#dec-135) · Site: teto no mini teste, limites com trava e o registro da demonstração
- [DEC-143](../decisoes.md#dec-143) · Política de Privacidade v18: o que muda e quando vale
- [DEC-144](../decisoes.md#dec-144) · Política v18 também declara a IA da Central, tira o backup da seção 8 e cita o recebimento de e-mails
- [DEC-150](../decisoes.md#dec-150) · Termos v7 no banco antes do site: a chave `termos_v7` (nível 3, data gravada uma vez) e as duas regras (contrato novo × quem já é cliente)
- [DEC-151](../decisoes.md#dec-151) · Política v19 e Termos v7: sem promessa de backup diário nem de atualização periódica
- [DEC-152](../decisoes.md#dec-152) · CSP em todas as páginas do site; estilos livres só no chat e nos Termos v1 a v6; a demonstração do antigo cliente Enterprise fica de fora
- [DEC-154](../decisoes.md#dec-154) · E-mail recebido: o aviso interno leva só o aviso e o domínio do remetente; o e-mail se lê no Resend (substituída por DEC-184)
- [DEC-153](../decisoes.md#dec-153) · O projeto do antigo cliente Enterprise não muda mais (o repositório vai ser excluído) (substituída por DEC-221)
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
- [DEC-605](../decisoes.md#dec-605) · A comparação com outras empresas pelo nome, só com o que elas publicam, com link e data
- [DEC-210](../decisoes.md#dec-210) · GEO: os robôs pelo nome no `robots.txt` (Bytespider barrado) e as páginas de uso fora, o `lastmod` conferido, uma oferta por preço nos dados estruturados, a aba "A RXSync" nas Dúvidas, um PR por guia e sem `llms.txt`
- [DEC-213](../decisoes.md#dec-213) · O painel antigo sai por inteiro (a página de passagem, o aviso do `?t=` e as assinaturas antigas das funções)
- [DEC-214](../decisoes.md#dec-214) · As demonstrações por link saem do sistema inteiro: `demo/clinica/`, o workflow 43 e a Política v23
- [DEC-219](../decisoes.md#dec-219) · Termos v9 e Política v24 (aplicam a DEC-195, a DEC-216 e a DEC-218); a chave `termos_v9` (`sql/105`); quem contratou numa versão mais nova que a de quem já é cliente segue nela
- [DEC-221](../decisoes.md#dec-221) · O projeto do antigo cliente Enterprise sai por inteiro (a demonstração por link do antigo cliente Enterprise, o workflow 42, as `demo_*` e a Política v25); o plano Enterprise e a API ficam
- [DEC-224](../decisoes.md#dec-224) · A prospecção saiu do site: o código `?ref=`, o aviso do clique, a origem do clique e a da campanha no cadastro (o `data-origem` fica só para o Google Analytics); Política v26
- [DEC-237](../decisoes.md#dec-237) · Os Termos v10 (a BrasilAPI, o sslip.io e o Reservio no Anexo II); a chave `termos_v10` (`sql/115`); um e-mail só com a v9
- [DEC-276](../decisoes.md#dec-276) · Os Termos v11 e a Política v29: a versão única da DEC-262, sem a retomada, com o suporte e as mensagens da assistente da RXSync; o link de todas as páginas na v11
- [DEC-289](../decisoes.md#dec-289) · O fechamento: os eventos do Google Analytics, o molde F e a regra do navegador do contratar no estado de depois do CP-3
- [DEC-286](../decisoes.md#dec-286) · Os Termos v12 (a resposta à Q-CP3-10): o contratar novo como ele é; o `contratar.html` e o painel gravam a v12; o link de todas as páginas na v12; a chave `termos_v12` (`sql/139`)
- [DEC-241](../decisoes.md#dec-241) · O card do CFM da página inicial sem "Pronta para", conferido com a resolução (a pergunta frequente e o JSON-LD também; o guia foi conferido e ficou como estava)
- [DEC-259](../decisoes.md#dec-259) · A caixa do WhatsApp (desmarcada, opcional) no passo 1 do contratar, no teste ao vivo e no pedido de demonstração; a campanha (`utm_source`, `utm_medium`, `utm_campaign`) volta ao cadastro, pelo 20; a origem no pedido de demonstração, pelo 41; Política v28
- [DEC-261](../decisoes.md#dec-261) · O e-mail ao Jean do pedido de demonstração (41) e do teste ao vivo (40); o lead novo sempre à Maria com a chave (`sql/123`)
- [DEC-452](../decisoes.md#dec-452) · O limite de 3 avisos da clínica parada vale depois da entrega (`sql/254`)
- [DEC-450](../decisoes.md#dec-450) · O `onboarding.parado` conferido na fila pela mesma regra que o cria (`sql/252`)
- [DEC-449](../decisoes.md#dec-449) · O `whatsapp.caiu`, o `whatsapp.voltou`, o `teste.acabando` e o `cliente.golive` na `maria_eventos` (`sql/251`)
- [DEC-448](../decisoes.md#dec-448) · O número da assistente e o de quem pediu para parar comparados com ou sem o 9 (`sql/250`)
- [DEC-447](../decisoes.md#dec-447) · O `cliente.pagou` na `maria_eventos` (`sql/249`); o `cliente.cancelamento` entrou no `sql/256` (DEC-455)
- [DEC-441](../decisoes.md#dec-441) · O `cliente.pagou`, a hora do go-live e os avisos com o telefone nulo (`sql/248`); hoje, ligados
- [DEC-475](../decisoes.md#dec-475) · O teste ao vivo com a Clínica Vila Modelo, a conversa já aberta e o contato pedido nela; o fluxo em [teste-ao-vivo](../front/teste-ao-vivo.md); Política v42 (`sql/265`)
- [DEC-440](../decisoes.md#dec-440) · O mini teste avisa a Maria 30 minutos depois da última mensagem, e não avisa quem já criou a conta (`sql/247`)
- [DEC-439](../decisoes.md#dec-439) · A API oficial e o iClinic no FAQ (R-046 e R-047), e o mini teste (40) que não afirma integração que não existe
- [DEC-505](../decisoes.md#dec-505) · No mini teste, sobre outro sistema: não sincroniza, a agenda pode ser trazida e o link é a segunda opção; o ControleODONTO tem resposta própria
- [DEC-438](../decisoes.md#dec-438) · "Maria: avisada" só com o evento gravado por ela, a espera de até 1 hora, o aviso na 5ª falha e o `venceu` (`sql/246`, o 44 e os Leads)
- [DEC-260](../decisoes.md#dec-260) · O aviso à Maria: a fila `maria_saida`, os gatilhos do 20, do 40 e do 41 e o workflow 44, ligados no PR 12; nada sai antes da chave do Jean (`sql/122`)
- [DEC-530](../decisoes.md#dec-530) · O 46: a saída que chega atrasada só apaga o que é de antes do `ocorrido_em` (`sql/307`)
- [DEC-278](../decisoes.md#dec-278) · O workflow 46: o `pessoa.saiu` da Maria bloqueia a pessoa nos avisos à Maria, sem apagar o cadastro (`sql/134`); hoje, ligado, e apagando pela DEC-486
- [DEC-266](../decisoes.md#dec-266) · O chat da Maria no site (o passo 15, desenho aprovado em `docs/front/chat-maria.md`): a janela pede a dúvida, o nome, o WhatsApp e a caixa, e a conversa segue no WhatsApp; a reserva na Central; o Chatwoot sai no passo 16. O código saiu: o `sql/125`, o 45, o aviso do 44 e a janela (`assets/chat-maria.js`)
- [DEC-268](../decisoes.md#dec-268) · O teto geral de 30 pedidos do chat por hora (`sql/126`): o 45 responde 503 e o site mostra "Não consegui enviar"; e a página inicial cabe em 1024 px mesmo com a letra de reserva (o menu do topo mais justo de 1024 a 1199 px; o `site_celular.mjs` confere de 820 a 1280 px, com e sem a fonte do site)
- [DEC-269](../decisoes.md#dec-269) · O teto geral do chat avisa o Jean uma vez por hora: o 45 manda ao 02 (Alertas: a Central, o aparelho e o e-mail); não vai à Maria, por decisão do Jean (`sql/127`)
- [DEC-301](../decisoes.md#dec-301) · O `onboarding.html` e o `conectar.html` viram páginas sem script que levam ao painel (`/painel/#codigo`); o cadastro antigo segue no primeiro acesso do painel (o CP-5)
- [DEC-293](../decisoes.md#dec-293) · O chat do site só cai com a fila parada de verdade (2 pedidos há mais de 10 minutos ou 1 há mais de 30, entre os das últimas 2 horas) e a queda avisa Alertas uma vez por hora, pelo 44 (`sql/145`)
- [DEC-348](../decisoes.md#dec-348) · Liga o aviso à Maria de quem criou a conta e parou no meio do cadastro (`sql/191`): o `onboarding.parado` na `maria_eventos` e a chave `retomada_maria_conectar`
- [DEC-291](../decisoes.md#dec-291) · O chat do site ligado do lado da RXSync (`sql/144`, o último da ordem do Merge, depois de a Maria ler a base legal: o `chat.iniciado` na `maria_eventos`); sem a caixa (`sql/143`) (a base legal do pedido do titular, `base_legal` no pedido e no `consentimento` do evento); sem o nome da Maria e sem "assistente virtual" na janela ("RXSync" e "Atendimento automatizado"); sem o atalho para o chat da equipe; fora do ar, o formulário de contato (numa aba nova nas páginas com `data-chat-fora`); o estado espera 5 segundos e é perguntado de novo a cada abertura até o "sim", sem campo para escrever enquanto espera; na Central, "Pediu resposta"; Política v31 (o "pedido no chat do site" e o "chat da equipe" com nomes distintos)
- [DEC-267](../decisoes.md#dec-267) · O e-mail do lead ao Jean com o link do lead na Central e o teto de 30 por dia, com um resumo (mudou na DEC-520)
- [DEC-561](../decisoes.md#dec-561) · Os Termos v20 e a Política v48; a frase do teste ao vivo e a da página do painel
- [DEC-539](../decisoes.md#dec-539) · A Política v47: o cadastro não concluído, até 12 meses (`sql/315`)
- [DEC-534](../decisoes.md#dec-534) · A Política v46: o que o pedido do código guarda (`sql/310`)
- [DEC-528](../decisoes.md#dec-528) · O 47 sem o e-mail e sem a consulta à Maria (`sql/305`); a Política v45
- [DEC-494](../decisoes.md#dec-494) · Os Termos v19 e a Política v44: as cópias de segurança e a aprovação do responsável técnico; o passo 2 do "como funciona" da página inicial
- [DEC-487](../decisoes.md#dec-487) · A Política v43 e os contatos que a Maria procurou, no CRM
- [DEC-496](../decisoes.md#dec-496) · Os campos e os fatos novos do CRM com a Maria (42) e o retrato com a coluna
- [DEC-485](../decisoes.md#dec-485) · O CRM dos leads acertado com os fatos a cada 5 minutos pelo 44, com a chave ligada
- [DEC-486](../decisoes.md#dec-486) · Os workflows 42 e 43, o `crm.mudou` e o `crm.saiu`, e o "pare" que apaga; hoje, ligados
- [DEC-464](../decisoes.md#dec-464) · O contrato das portas da Maria (46, 48 e 49) em `docs/api/rxsync-maria.v1.json`, conferido em todo PR
- [DEC-489](../decisoes.md#dec-489) · O 49 responde também o `agenda_volta_em` (`sql/278`)
- [DEC-463](../decisoes.md#dec-463) · O 49 responde também a `relacao` (cliente ou lead) e o `etapa_codigo` (`sql/260`)
- [DEC-455](../decisoes.md#dec-455) · O cancelamento, a parada aos 14 dias e a mensalidade em atraso na `maria_eventos` (`sql/256`)
- [DEC-279](../decisoes.md#dec-279) · Os avisos das clínicas clientes à Maria pela `maria_saida` (`sql/135`, o PR 17): 8 tipos, hoje ligados; o 44 roda a `rx_maria_parados` uma vez por dia
- [DEC-303](../decisoes.md#dec-303) · O workflow 47 e a `parar-de-receber.html`: a retomada do cadastro por e-mail (`sql/153`), com o "não quero receber" e a consulta à Maria; nasce desligado (o CP-6) (o e-mail, a consulta e a página saíram na DEC-528)
- [DEC-309](../decisoes.md#dec-309) · O mini teste (40) grava o consumo do cache de prompt da OpenAI no teste, só números, sem mudar o pedido à OpenAI (`sql/156`)
- [DEC-324](../decisoes.md#dec-324) · O mini teste: valores de exemplo ditos como exemplo e só se perguntarem, o próximo passo (o horário da avaliação) em toda resposta e a origem "página inicial" (`sql/171`)
- [DEC-288](../decisoes.md#dec-288) · O Chatwoot sai do site (o passo 16): sem o chat da equipe e sem o `rxChat.equipe()`; o `?suporte=1` abre a janela do chat do site; a página inicial sem o Chatwoot e sem estilo livre na regra de segurança; o Chatwoot só na `teste.html`; Política v38
- [DEC-410](../decisoes.md#dec-410) · O workflow 49: a Maria pergunta o estado de uma clínica ou de um lead que ela conhece (`sql/225`), com a chave só de leitura, a lista fixa de campos e o registro de 90 dias; ligado pelo `sql/227`
- [DEC-413](../decisoes.md#dec-413) · O workflow 49 ligado: a `maria_estado` a SIM (`sql/227`)
- [DEC-415](../decisoes.md#dec-415) · O limite do 49 com trava: a conta e o registro sob a trava do limite geral e a do código (`sql/228`); o contrato não muda
- [DEC-341](../decisoes.md#dec-341) · O workflow 48: o `lead.atualizado` da Maria chega à Central (`sql/182`); o lead vai a "Em conversa" ou "Não quis"; ligado pelo `sql/185`
- [DEC-325](../decisoes.md#dec-325) · De onde a pessoa veio: só o domínio, guardado na aba e mandado com o teste, o chat e o pedido de demonstração; "veio de" na Central › Leads; Política v35 (`sql/172`)
- [DEC-344](../decisoes.md#dec-344) · O chat do "Fale com o suporte": a origem `suporte` no 45 e no `chat_pedidos`, e a `origem.canal` `suporte` no `chat.iniciado` (`sql/188`); a Maria atende como suporte
- [DEC-350](../decisoes.md#dec-350) · A página inicial com imagens e o painel como software: o print do passo 2 e o tour de 4 telas em `#gestao` (as fotos de banco saíram, DEC-497)
- [DEC-499](../decisoes.md#dec-499) · O site editado com corte: o detalhe em dobras, botões em uma linha, o produto uma vez só e nada flutuando no celular
- [DEC-497](../decisoes.md#dec-497) · O visual institucional do site: o produto na abertura, o topo e o rodapé iguais, o verde profundo e os cookies numa faixa fina
- [DEC-358](../decisoes.md#dec-358) · A caixa do site apagada no Chatwoot (12/12/2026): a `index.html` sem o Chatwoot na tabela da regra de segurança; a `teste.html` é a única página com ele (o chat de teste da clínica)
- [DEC-367](../decisoes.md#dec-367) · O refino visual (etapas 0, 1, 2 e 4; a 1 é a página inicial; a 2, as outras páginas e o modelo dos guias; a 4, a limpeza: as páginas de uso nos tokens e as pranchetas do refino fora): o Âncora refinado (só a Inter, a escala de 8 tamanhos, título de uma cor, cantos, borda suave, tempos, sombra só no que flutua, margem do foco) e o conferidor de SEO e velocidade
- [DEC-607](../decisoes.md#dec-607) · O mini teste no Claude Haiku 5.5, com o Sonnet 5.6 de reserva (`sql/377`); a OpenAI sai do site; a Política v51
- [DEC-492](../decisoes.md#dec-492) · Substituída no mini teste pela DEC-607: O mini teste no GPT-6 Luna com a chave `ia_nova` (`rx_ia_mini_teste_modelo`, `sql/282`); se a IA falhar, demorar ou responder fora do formato, com a chave ligada ou não, a mesma mensagem vai uma vez ao GPT-5.6 Luna (até 90 segundos no total)
- [DEC-430](../decisoes.md#dec-430) · O custo da IA sem nada de fora (`sql/240`): o áudio e o documento do 10, o mini teste do 40 e a volta da reserva do 09 gravam na `ia_uso` pela `rx_ia_uso_registrar`; o Whisper pelo preço por minuto (`audio_segundos`)
- [DEC-445](../decisoes.md#dec-445) · O 41 avisa na Central o e-mail das caixas da AVX, só com a caixa e o domínio: a exceção do Jean à separação entre os projetos (ADR 0011)
- [DEC-481](../decisoes.md#dec-481) · As páginas de apoio com o mesmo símbolo, as tabelas dos guias no celular, e o molde dos depoimentos fora da página inicial
- [DEC-482](../decisoes.md#dec-482) · O passo 1 da página inicial e a R-015: o plano se escolhe no painel, depois
- [DEC-504](../decisoes.md#dec-504) · O `cliente.cancelamento` com até onde a clínica chegou, o aviso ao Jean que é da Maria e a `saida` no retrato do CRM (`sql/287`)
- [DEC-503](../decisoes.md#dec-503) · O 41 não avisa o e-mail do próprio sistema ao `jean@`; o alarme do 01 ao `contato@` continua avisando (mudou na DEC-520)
