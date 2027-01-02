# Funcionalidades da plataforma

[← Mapa](README.md)

Tudo o que a plataforma faz, separado pelo ambiente onde vive: o que é, onde está, quem usa, que plano libera, a situação
e as decisões e Issues ligadas. Depois, as comunicações entre os ambientes e o que está fora de ordem quando o catálogo é
comparado com os Termos v6, a Política, o site, o mapa e as Issues.

- **Base:** `rxsync-sistema` b319696 e `rxsync` ed9f3d7 (22/10/2026), aprovado pelo Jean em 22/10/2026, e atualizado no
  PR 1 da ordem de 22/10 (pacotes 4a, 4b e 5: DEC-131 a DEC-143), no PR 2 (`rxsync` #76: as telas do painel e da Central e
  a Política v18), no PR 3 (a IA da Central, DEC-145 a DEC-147) e no PR 4 (`rxsync` #77: a tela da IA e das Métricas). Os achados N-11 a N-17 estão também no
  [cruzamento de 21/10](../auditorias/2026-10-21-cruzamento.md), seção 5; os N-18 a N-28, no
  [cruzamento de 22/10](../auditorias/2026-10-22-cruzamento.md).
- **Quando muda:** todo PR que acrescenta, tira ou muda uma funcionalidade (ou a situação dela) atualiza esta página no
  mesmo PR, como as outras páginas do mapa (DEC-008, DEC-130). Os detalhes de cada fluxo continuam nas páginas por área.
- **Rebranding do front (DEC-156, concluído em 26/10/2026):** o painel novo (seção 3, com o lugar novo de cada item), a 404 e a
  identidade (1.23 e 1.24), a Central clara (6.65) e os e-mails (9.06); conferido no pente fino de 26/10/2026
  ([`docs/auditorias/2026-10-26-pente-fino-rebranding.md`](../auditorias/2026-10-26-pente-fino-rebranding.md)).
- **Decisões de 26/10/2026 (PR A de 27/10, DEC-157 a DEC-169):** o backup manual (7.34, 6.60), o fim do `?t=` (3.04,
  C6), o Resend em observar (C-14, C1), as credenciais (7.28, 9.07, C3), as provas da #101 (A2, A7, 9.15) e o jurídico sem
  advogado (`docs/lgpd/`).
- **Auditoria de fluxo e design (01/11/2026; as correções no `rxsync-website` e aqui, DEC-187):** os itens do plano da #225 que faltavam (2.19 a 2.21, 3.66 a 3.68, 6.68), o
  mensageiro antigo que saiu (1.02, 1.05, 6.02, 6.06, 7.02, 7.03, 9.07) e os números repetidos 6.55 e 6.56 (os novos viraram 6.66 e
  6.67); ver [`docs/auditorias/2026-11-01-fluxo-e-design.md`](../auditorias/2026-11-01-fluxo-e-design.md).
- **As demonstrações por link saíram (13/11/2026, DEC-214, #266):** 1.14 a 1.16, 6.49, 6.50, C-32 e C8 ficam riscadas,
  sem reaproveitar o número; o formulário "Pedir demonstração" (1.05) continua.
- **A prospecção saiu (01/12/2026, DEC-224, #295):** 1.11, 6.39 a 6.48, 7.10 a 7.14, 7.25, 9.10 e C-43 a C-46 ficam
  riscadas, sem reaproveitar o número; o "Custo de IA" de Métricas (6.63) fica, só com o assistente da Central.
- **IA da Central:** o servidor entrou no PR 3 (workflow 06 e `sql/061`, DEC-145 a DEC-147) e a tela no PR 4 (`rxsync`
  #77): linhas 6.61 a 6.64.

## Catálogo

**Legenda da situação:**
- ✅ **no ar**;
- 🔘 **por botão/chave**: só com o botão `func_*` da clínica ou a chave da Central ligados;
- ⏸️ **desligada**: existe, mas a chave ou o caminho está parado hoje;
- 🟡 **pela metade**;
- 🧩 **só no código, sem tela**;
- ❌ **prometida e não existe** (Termos, Política ou site);
- 📐 **desenhada**: o desenho saiu para o Jean aprovar; o código só depois do ok dele;
- 🏗️ **aprovada, a construir**: o Jean aprovou o desenho; o código vem depois;
- 🚧 **em construção**: parte do código saiu (o servidor, por exemplo); o resto vem nos próximos PRs.

**Plano:** "todos" = Essencial, Gestão e Enterprise; "Gestão" = Gestão e Enterprise, ou o recurso liberado pela Central
(`rx_recursos`, DEC-063); "Enterprise" = só o Enterprise (não se libera). Pela `rx_plano`: vazio ou desconhecido é
Essencial (DEC-102).

**Quem usa:** visitante · clínica (o dono) · equipe (até 3 pessoas, DEC-115) · paciente · Jean · rotina (relógio do n8n).

### 1. Site público (`rxsync.com.br`, GitHub Pages)

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 1.01 | Página inicial | Na ordem da P7 (26/10/2026): topo com uma chamada só ("Testar 7 dias grátis, sem cartão") e o link para pedir uma demonstração, faixa de confiança (24 h, passagem para a equipe, LGPD, só o administrativo), teste da assistente, calculadora com os números do problema, como funciona, o que ela faz, o painel da clínica (`#gestao`: "Ver o painel por dentro", DEC-201; desde a DEC-350, o tour de 4 telas, que abre em Hoje), segurança, planos, dúvidas, contato (desde a DEC-198, de 03/11/2026, sem "Sua equipe no controle" e com 15 Dúvidas, 19 desde a DEC-210, com a aba "A RXSync"; relatório em `docs/auditorias/2026-10-26-landing-page.md`); desde 31/10/2026 (DEC-174), a conversa ilustrativa também no celular, sem barra fixa, topo com movimento leve e o botão do chat igual ao do Chatwoot; desde 04/11/2026 (DEC-202), a conversa do topo e o print do painel numa moldura de celular (a conversa inteira no celular), o "R$" com espaço fixo e a Implantação e o rodapé dos planos mais curtos; desde 11/12/2026 (DEC-350), o print do passo 2 em "Como funciona"; desde 23/12/2026 (DEC-497), o visual institucional: a Agenda do painel e a conversa na abertura, as telas grandes, a ficha dos documentos em Segurança, os cookies numa faixa fina e nenhuma foto de banco; desde a DEC-499 (23/12/2026), a edição com corte: a conversa que vira consulta na abertura, "O que faz" e o painel antes da calculadora, o detalhe em dobras, a chamada "Começar grátis" e, no celular, o chat pelo menu | `index.html` | visitante | — | ✅ | DEC-111, DEC-117, DEC-174, DEC-175, DEC-350, DEC-497, DEC-499 · #149, #225 |
| 1.02 | Teste a assistente (mini teste) | A conversa já aberta na página, com a Clínica Vila Modelo, de exemplo e igual para todos: a pessoa diz o que quer marcar, informa o nome, o WhatsApp e o aceite na conversa e segue (DEC-475); até 5 mensagens (e até 8 chamadas à IA) com uma assistente que marca numa agenda de mentira guardada só no servidor (o site mostra só a conversa, DEC-204); Central › Avisos (Vendas) recebe só a especialidade (DEC-184); o consumo da IA no teste fica gravado, só números, para medir o cache de prompt (DEC-309); os valores do modelo são de exemplo, ditos só se a pessoa pergunta e sempre como exemplo, e cada resposta termina oferecendo o horário da avaliação (DEC-324) | `index.html` › 40 `/mini-teste-iniciar`, `/mini-teste-mensagem` · `mini_teste` | visitante | — | ✅ | DEC-042, DEC-134, DEC-135, DEC-204, DEC-309, DEC-324, DEC-475 |
| 1.03 | Calculadora "Faça a conta" | Estima as consultas perdidas por mensagem sem resposta; tudo no navegador; logo depois do problema desde 26/10/2026 | `index.html#calculadora` | visitante | — | ✅ | DEC-111 |
| 1.04 | Cartões dos planos e preços | Mostram Essencial, Gestão ("Recomendado"; primeiro no celular) e Enterprise (sob consulta) com os preços oficiais, mensal ou anual ("até 2 meses grátis"); abaixo, a comparação de 8 linhas, a lista completa de cada plano em "Ver tudo o que inclui" e a caixa "O que a implantação de R$ 999 inclui" (o que inclui e quando é cobrada, DEC-164, `rxsync` #87) | `index.html#planos`; `scripts/precos_oficiais.json` (o `verificar_site.mjs` confere) | visitante | todos | ✅ | DEC-048, DEC-117 |
| 1.05 | Pedido de demonstração (formulário) | Guarda o pedido 180 dias; Central › Avisos (Vendas) recebe só "veja na Central" (DEC-184) | `index.html#contato` › 41 `/formulario-site` · `pedidos_demonstracao` | visitante | — | ✅ (aviso só dentro do limite) | DEC-061, DEC-135 |
| 1.06 | Dúvidas | Perguntas frequentes, estáticas (com "O que é a Implantação completa?", DEC-182; antes, "Por que existe a implantação de R$ 999?", DEC-164) | `index.html#duvidas` | visitante | — | ✅ | DEC-117, DEC-182, DEC-497 |
| 1.07 | Depoimentos | Seção pronta, escondida até haver depoimento real com autorização | `index.html#depoimentos` (`hidden`) | — | — | 🟡 (escondida de propósito) | DEC-111 |
| 1.08 | Aviso de cookies | Google Analytics só depois de "Aceitar"; "Preferências de cookies" no rodapé das 4 páginas com Google Analytics (inicial, painel, Preços e contratar; o `verificar_site.mjs` exige, DEC-200) | `assets/consentimento.js` · `localStorage` `rx_cookies` | visitante | — | ✅ | DEC-112 |
| 1.09 | Google Analytics | Visitas e eventos: na página inicial, os da seção do site (desde a DEC-350, também o `tour_painel`, com a aba escolhida no tour do painel); no `contratar.html`, desde a DEC-285, só o `begin_checkout` (sem valor) e o `sign_up` (método `codigo_email`); o `onboarding.html` continua medindo as visitas ; não carrega no aparelho que entra no painel ou na Central (DEC-574) | `index.html`, `contratar.html`, `onboarding.html` | visitante | — | ✅ (com aceite) | DEC-112, DEC-285, DEC-350 |
| 1.10 | ~~Chat de suporte da RXSync~~ | Saiu com a DEC-288 (o passo 16 do plano da Maria): o chat do site é só o da Maria (7.39), e o `?suporte=1` abre a janela dele | — | — | — | — | DEC-112, DEC-152, DEC-288 |
| 1.11 | ~~Origem do link de convite (`?ref=`)~~ | Saiu (DEC-224) | — | — | — | — | DEC-224 |
| 1.12 | Política de Privacidade | Versão 2027-01-v51 (DEC-607: a OpenAI deixa de gerar respostas, seção 6); antes, a v50 (DEC-616: os retornos da assistente, seção 5, e as mensagens novas ao paciente, seções 4 e 8); antes, a v49 (DEC-602: a citação da caixa do WhatsApp, seção 5); antes, a v48 (DEC-561: os retornos da assistente no 1º, 3º e 7º dia, seção 5, e a cópia a cada 2 dias, seção 8); antes, a v47 (DEC-539: o cadastro não concluído, até 12 meses, seção 8); antes, a v46 (DEC-534: o que o pedido do código guarda, seção 8); antes, a v45 (DEC-528: sai o lembrete do cadastro por e-mail, seções 3, 5, 6 e 8); antes, a v44 (DEC-494: a aprovação do responsável técnico é opcional e as cópias de segurança, seções 3, 5 e 8); antes, a v43 (DEC-487), a v42 (DEC-475) e a 2026-12-v38 (DEC-288: sai o chat da equipe pelo Chatwoot); antes, a 2026-12-v32 (DEC-299: o programa de indicação, seções 3 e 8); antes, a 2026-12-v27 (DEC-235: o sslip.io também no chat do site e no WhatsApp; antes, a v26 da DEC-224, sem a prospecção; antes, a v25 da DEC-221, sem a demonstração sob medida, e a v24 da DEC-219; sem promessa de backup diário desde a v19, DEC-151) | `privacidade.html` | todos | — | ✅ | DEC-047, DEC-125, DEC-167, DEC-224, DEC-235 · #104, #105 |
| 1.13 | Termos de Uso (v1 a v20) | Imutáveis; a v20 (DEC-561, `sql/330`): a pausa pedida à RXSync (8.4), o Anexo II aceito junto (13.1), a importação da agenda (5.6) e a cópia a cada 2 dias (6.5); antes, a v19 (DEC-494, `sql/284`): as cópias semanais do servidor (6.5 e 19.3) e a aprovação do responsável técnico, opcional, no painel até o go-live e por escrito depois (9); e o Reservio em todos os planos (Anexo I, item 2); antes, a v18 (DEC-428, `sql/238`) vale desde o Merge do par dela: o item 8 do Anexo V (a RXSync pode tirar do programa de indicação quem usar o link de forma indevida; os meses já ganhos ficam) e o item 7 sem parecer adiamento; antes, a v17 (DEC-403, `sql/219`), só o nome do plano "Gestão"; antes, a v16 (DEC-339, `sql/181`) vale desde o Merge do par dela: a aprovação do responsável técnico deixa de ser condição para o go-live; antes, a v13 vale para contrato novo desde o Merge do par da DEC-299 (o Anexo V, o programa de indicação; `termos_versoes`, `sql/149`); antes, a v12 desde o Merge do par da DEC-286 (o contratar novo como ele é: sem CPF nem CNPJ e com o aceite único, o registro do aceite como o código guarda, um teste por WhatsApp e o painel também só com um código no e-mail); antes, a v11 desde o Merge do par da DEC-276 (sem a retomada, a pausa de 12, 24 ou 48 horas, o suporte pelo WhatsApp de atendimento e as mensagens da assistente da RXSync ao responsável pela conta); antes, a v10 desde o Merge do #312, na trilha 1 da Fase 4 (DEC-237; a v9 desde 19/11/2026, DEC-219; a v8 desde 01/11/2026, DEC-182); para quem já é cliente, desde a DEC-290 (`sql/142`), 30 dias depois do aviso por e-mail àquela clínica, que o Jean manda à mão (DEC-501), ou no aceite pela faixa; sem chave na Central (antes, a chave de cada versão, da `termos_v7` à `termos_v12`, ligada pelo Jean no dia do e-mail à mão). A versão nova se publica pelo SQL do PR dela (`termos_versoes`, com a data do documento). A v11 é a versão única da DEC-262 (um e-mail de 30 dias, um aceite). | `termos/2026-10-v1..v7.html`, `termos/2026-11-v8.html`, `termos/2026-11-v9.html`, `termos/2026-12-v10.html`, `termos/2026-12-v11.html`, `termos/2026-12-v12.html` a `termos/2026-12-v18.html` · `rx_termos_vigente`, `termos_versoes` | todos | — | ✅ | DEC-047, DEC-107, DEC-113, DEC-150, DEC-151, DEC-219, DEC-276, DEC-286, DEC-290, DEC-339, DEC-403, DEC-428 |
| 1.14 | ~~Demonstração por link~~ | Saiu no `sql/102` (DEC-214): `demo/clinica/`, o workflow 43 e as tabelas `demonstrac*` não existem mais; um link antigo cai na página "não encontrada" | — | — | — | — | DEC-214 |
| 1.15 | ~~Manual, fluxogramas e tutorial da demonstração~~ | Saiu com a 1.14 (DEC-214) | — | — | — | — | DEC-214 |
| 1.16 | ~~IA simulada da demonstração~~ | Saiu com a 1.14 (DEC-214) | — | — | — | — | DEC-214 |
| 1.17 | ~~Demonstração do antigo cliente Enterprise ~~ | Saiu pela DEC-221 (#267): a demonstração por link do antigo cliente Enterprise do site, o workflow 42 e as tabelas e funções `demo_*` (`sql/107`) | — | — | — | saiu | DEC-221 · #267 |
| 1.18 | Teste da assistente no site (`teste.html`) | Chat com a caixa de teste da clínica, antes ou durante o teste grátis | `teste.html?token=` › Chatwoot › 10 | clínica | todos | ✅ | — |
| 1.19 | SEO e GEO | Título, descrição, dados estruturados (desde a DEC-210, uma oferta por preço, conferida com o `precos_oficiais.json`), `sitemap.xml` com o `lastmod` conferido, `noindex` nas páginas privadas; o `robots.txt` com os buscadores, as buscas dos assistentes de IA e os robôs de treino pelo nome (Bytespider barrado) e as páginas de uso fora; as Dúvidas com "O que é a RXSync?", "Para quem é?", "Quanto custa?" e "Como funciona?"; o `llms.txt` na raiz, escrito à mão (DEC-408); o aviso IndexNow das páginas novas ou mudadas, depois do Merge (`rxsync` #309). O Bing, as 8 perguntas do mês e o canal "IA" do Analytics: `docs/geo.md` | `index.html`, `sitemap.xml`, `robots.txt`, `indexnow.yml` | buscadores e assistentes de IA | — | ✅ | DEC-117, DEC-210, DEC-408 |
| 1.20 | Fontes e bibliotecas no próprio site | Inter (a Figtree saiu, DEC-367), Tailwind gerado, Lucide; nada de CDN | `assets/fontes`, `assets/vendor` | — | — | ✅ | DEC-117 · (#93 fechada) |
| 1.21 | Promessas da página inicial com prova | Só o que o `docs/lgpd/promessas.md` comprova | `index.html#seguranca` | visitante | — | ✅ ("dados apagados 15 dias depois" vale; a Política v18 não promete mais backup nem ambiente de testes; os Termos v7 também não: sem backup diário; promessa retirada na v7) | DEC-111 · #101 (N-07), #100 |
| 1.22 | Integração com sistema de gestão por API aberta (cartão do Gestão) | O site diz "em implantação", igual ao Anexo I | `index.html#planos` | — | Gestão | ❌ (em implantação, declarado) | DEC-117 · Anexo I, 3.1 |
| 1.23 | Página não encontrada (404) | No visual do Âncora, com "Ir para a página inicial" e "Entrar no painel da clínica" | `404.html` | visitante | — | ✅ | DEC-156 |
| 1.24 | Identidade e prévia de compartilhamento | Favicon de 32 e 512 px, ícone da Tela de Início de 180 px e `theme-color` branco em todas as páginas; prévia (`og:*`, `twitter:*`) com a `og-rxsync.png` nas públicas; o `verificar_site.mjs` trava sem elas | `assets/icones/`, `assets/og-rxsync.png` | — | — | ✅ | DEC-156 |
| 1.25 | Guias do site | A fonte em Markdown (`guias/_fonte/`, não publicada), o molde com as 10 peças, o montador (páginas, sitemap e o link "Guias"), o rascunho com noindex, endereço fixo e nenhum JavaScript. Lote 1 (28/10/2026): 6 guias publicados, a página Guias e o "Guias" no menu e no rodapé da página inicial; o exemplo saiu. Lote 2 (05/12/2026): mais 6 (secretária virtual, áudio, LGPD, calculadora de faltas, lista de espera e encaixe, como escolher um sistema), um PR por guia e publicados juntos pelo último PR do lote. Lote 3 (05/12/2026): mais 4. Em 01/01/2027, o guia 17 compara dez empresas pelo nome, com link e data (DEC-605). Fontes de cada guia em `docs/front/guias-fontes.md`; lista de trabalho em `docs/front/guias.md` | `guias/` · `scripts/montar/guias_montar.mjs` | visitante | — | ✅ | DEC-172, DEC-605 |
| 1.26 | Google Analytics para o Google Ads | O anúncio leva à página inicial; a página do anúncio, `/assistente-whatsapp-clinica/`, saiu em 19/12/2026 e só leva a ela (DEC-514); Consent Mode básico; `begin_checkout`, `sign_up` (principal), `purchase`; gclid e UTMs na aba, só para o Google Analytics (a origem curta no cadastro saiu, DEC-224); Search Console pelo TXT do domínio | `assets/consentimento.js`, `contratar.html` | visitante | — | ✅ | DEC-191, DEC-224, DEC-514 |
| 1.27 | Página do painel | `/painel-da-clinica/` (indexada, no `sitemap.xml`; topo e rodapé dos guias, caminho Início › Painel da clínica nos dados estruturados e `scroll_depth` desde a DEC-200; link no rodapé e no menu do celular da página inicial e dos guias): o assistente de gestão com o chat que se escreve sozinho (só o texto fixo: "Confirmar", "O que mudou" e o resumo da agenda; "Conversa ilustrativa"), um dia na clínica (Hoje, Agenda, Assistente › Valores, convênios e regras, Resultados), Pacientes, Equipe e Receber dos pacientes, com prints do próprio painel e o que é do Gestão marcado; a tabela do que vem em cada plano, sem preço | `scripts/fotos/painel_prints.mjs` (prints com a "Clínica Exemplo", telefones mascarados), `contratar.html` (a origem do clique saiu, DEC-224) | visitante | — | ✅ | DEC-199, DEC-200 |
| 1.28 | Apresentação para clínicas (página e PDF) | `/material/clinica/` (fora da busca, sem link no site): o documento institucional em A4, de 16 páginas, sem preço, para mandar a uma clínica interessada; o PDF sai da página, num endereço fixo | `scripts/montar/material_pdf.mjs`, `scripts/fotos/material_prints.mjs` e a Action `material.yml` do `rxsync-website` (o Release `material-de-vendas`) | clínica interessada | — | ✅ | pedido do Jean, 23/12/2026 |

### 2. Contratação, ciclo da clínica e saída

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 2.01 | Escolher plano e ciclo | Mensal, anual em 12x ou anual à vista; o servidor decide o preço (tabela `precos`). Desde a DEC-285, o contratar não escolhe plano: a conta escolhe em Conta › Plano e pagamento › "Escolher o plano" (3.56a, DEC-283) | painel › 24 `assinatura_escolher_plano` · `rx_conta_pagar` · `rx_precos` | dono | Essencial, Gestão | ✅ | DEC-048, DEC-283, DEC-285 |
| 2.02 | CEP e CNPJ automáticos | Endereço pelo CEP e razão social pelo CNPJ | painel (Conta › Plano e pagamento) › BrasilAPI (direto do navegador); saiu do contratar com a DEC-285 | visitante | — | ✅ | #104 |
| 2.03 | Cadastro (lead) | Grava a etapa 1, sem data nem IP de aceite; código `CLI-` com trava; o cadastro novo (lead e aceite) vai ao Jean por e-mail com o nome, o telefone, o código e o passo | 20 `/cadastro` · `rx_cadastro_novo` · Resend | visitante | — | ✅ | DEC-101, DEC-254 |
| 2.04 | Aceite dos Termos (v12 desde o par da DEC-286) e do Anexo II | Desde a DEC-285, uma caixa única dos Termos (com o Anexo II) e da Política no criar a conta, sem os Termos num quadro; grava a versão que a pessoa viu pela regra do contrato novo (`aceitas_contrato`), a hora, o IP, o navegador e, desde o `sql/139`, o nome, o e-mail e o WhatsApp de quem aceitou. O caminho anterior (os Termos preenchidos num quadro, `cadastro._aceite_termos`) saiu da página e o 20 ainda o aceita de uma página antiga aberta (DEC-281) | 20 `conta_pedir` e `conta_confirmar` · `conta_codigos` · `aceites_documentos` (contexto `cadastro_conta`) · `cadastro.versao_termos`, `data_aceite`, `ip_aceite`, `aceite_dpa` | visitante | — | ✅ | DEC-105, DEC-113, DEC-285, DEC-286 · clientes.md ponto "versão vem do navegador" |
| 2.05 | Teste grátis de 7 dias | Desde a DEC-285, toda conta criada pelo contratar começa no teste (sem plano e sem cartão; um teste por WhatsApp, 2.23); o teste conta a partir do go-live e libera tudo do Gestão (`rx_teste_libera`, sem o Enterprise, `sql/068`), e a faixa do teste em Hoje avisa isso. O botão "7 dias grátis" do caminho anterior (um teste por CPF/CNPJ) saiu da página | 20 · 24 · 25 · `rx_recursos` | visitante | Essencial, Gestão | ✅ | DEC-121 (cláusula 4.13), DEC-166, DEC-280, DEC-286 |
| 2.06 | Cobrança da contratação | Cliente, assinatura e, só se marcada, a Implantação completa no Asaas (DEC-182). Desde a DEC-283, a conta em teste sem plano pede a cobrança ao escolher o plano no painel, e o link vai ao e-mail da conta; o "Pagar agora" na tela era do contratar anterior (saiu da página com a DEC-285 e do 30 com a DEC-473) | 30 `/cobrar-agora`, relógio de 15 min | dono | todos | 🟡 (produção desde a DEC-388; o aviso de pagamento se prova no primeiro pagamento de verdade) | DEC-064, DEC-120, DEC-283, **N-15** |
| 2.07 | Pagamento confirmado | O aviso do Asaas marca "Pago" (valor conferido, sem repetir) | 30 `/asaas` · `asaas_eventos_vistos` | rotina | todos | 🟡 (produção desde a DEC-388; o aviso de pagamento se prova no primeiro pagamento de verdade) | DEC-120 |
| 2.07a | Pagamento fora do Asaas (Pix) | Primeiro vencimento combinado (`cobranca_inicio`), Implantação já paga (`implantacao_paga_em`), sem avisos do Asaas (`asaas_sem_avisos`); os Pix nos combinados da ficha; conta na receita mensal mesmo em implantação. Desde a DEC-223 (`pagamento_fora_asaas`, `sql/108`): o 31 nunca manda atraso, aviso de suspensão nem suspensão (só o alerta ao Jean) e o painel mostra "Pagamento por Pix combinado com a RXSync", sem cobranças nem "Pagar agora"; vencimento todo dia 15. Desde a DEC-226 (`sql/111`), a marca muda pela Central (6.28a), não mais por SQL | 30 "Quem cobrar", 31 "Decidir", 24 "Resumo da assinatura" · `sql/084`, `sql/108` (`rx_central_pagante`) | rotina | todos | ✅ (produção desde a DEC-388) | DEC-188, DEC-223 |
| 2.08 | Onboarding (link por e-mail) | Link de 7 dias para o formulário de implantação | 21 (10 min) · `token_onboarding` | rotina | todos | ✅ | — |
| 2.09 | Formulário de implantação | Saiu com a DEC-301 (o CP-5): o `onboarding.html` só leva ao painel, e o que o formulário pedia vem em "Sobre a clínica" (2.24, com a aprovação do responsável técnico) e no próximo passo em contexto (2.25a). O workflow 22, que recebia o formulário, saiu na DEC-472 | `onboarding.html` (página que leva ao painel) | clínica | todos | ❌ (saiu, DEC-301) | DEC-139, DEC-301 |
| 2.09a | Listas e painel pronto no fim | Tipos de consulta (duração hh:mm e valor), formas de pagamento por opção e listas (convênios, quem atende…) no modelo escrever › Adicionar; o 22 monta os textos, cria os médicos e tipos no Gestão e no teste e deixa o painel pronto para criar a senha; a última tela tem "Conectar o WhatsApp" e "Ir ao painel e criar a senha" | `onboarding.html` (até a DEC-301); 22 "Montar linha" e "Preparar o painel" (`sql/081`) | clínica | todos | ❌ (saiu, DEC-301) | DEC-177 · #225 · DEC-301 |
| 2.10 | Conectar o WhatsApp (QR) | Cria a instância, mostra o QR. Desde a DEC-301, só no painel ("Conectar o WhatsApp" do primeiro acesso, 2.25, e Conta › WhatsApp da clínica); o `conectar.html` só leva ao painel | painel › 23 `/conectar` · Evolution | clínica | todos | ✅ | DEC-094, DEC-097, DEC-301 |
| 2.11 | Go-live | Ao conectar: caixa do Chatwoot, FAQ ligada, `Ativo`, e-mail "está no ar" | 23 (5 min) | rotina | todos | ✅ | DEC-139 |
| 2.12 | Vigia do WhatsApp das clínicas | Queda com 10 minutos fora do ar (de 5 em 5 minutos, DEC-257) → Alertas, com há quantos minutos; o aparelho desfeito pelo próprio WhatsApp (401 ou 403) avisa na hora, com "precisa reconectar", na faixa, no e-mail e na Central, e nunca religa → Alertas, o e-mail "WhatsApp desconectado" à clínica e a faixa no painel (DEC-223: só com estado real do WhatsApp, nunca numa queda geral do nosso lado); voltou → Alertas, e a faixa some. Conexão travada (`connecting`) na queda confirmada: o "Restart" da Evolution, uma vez por queda (nunca numa queda geral), com alerta; nunca desconecta. O alerta da queda traz o motivo guardado pela Evolution (DEC-252) | 23 (5 min) · `estado_workflows` · 24 (`conta.whatsapp_desconectado`, `conta.whatsapp_precisa_ler`) | rotina | todos | ✅ | #84 (fechada), DEC-223, DEC-252, DEC-257 |
| 2.13 | Controle do teste grátis | Vale também para quem está com o WhatsApp desconectado, com o texto próprio nos e-mails (a pausa de propósito não encerra). Aviso 2 dias antes (com os números do teste e o que o plano não inclui, no teste novo), fim, religar ao pagar, parado 3 dias, apagar em 15 dias; jornada do teste novo: lembrete de conectar no dia 0 e resumo por e-mail, diário (o padrão) ou semanal, escolhido na Central por clínica | 25 (de hora em hora) · `rx_teste_jornada` · Central (Configurações da ficha) | rotina | todos | ✅ | DEC-038, DEC-121, DEC-166, DEC-330, DEC-502 |
| 2.14 | Contratado que não pagou | E-mail no dia 23; no dia 30 confere o Asaas e encerra | 25 · `rx_contrato_parado_encerrar` | rotina | todos | ✅ | DEC-121 |
| 2.15 | Gestão dos assinantes | Atraso (aviso aos 5 dias, suspensão aos 10; nunca para quem paga por Pix combinado, ver 2.07a), reativação, cancelamento, troca de valor (o resumo do dia saiu, DEC-520) | 31 (8h10) | rotina | todos | 🟡 (produção desde a DEC-388; o aviso de pagamento se prova no primeiro pagamento de verdade) | DEC-120, DEC-223 |
| 2.15a | Desistir em 7 dias, com devolução | Por escolha da RXSync (não é o arrependimento do CDC), a clínica que desiste em até 7 dias depois do primeiro pagamento recebe de volta o que pagou; pede por qualquer canal. O site diz isso no FAQ ("Como cancelo?") e nas condições; a devolução é à mão: o Jean estorna no Asaas e agenda o cancelamento na Central | à mão (Asaas e Central) | Jean | todos | ✅ (à mão) | DEC-302 |
| 2.16 | Cancelar e excluir a conta | Link de 24 h no e-mail do dono; confirmação em `conta-excluir.html`; 4 casos | painel › 29 `conta_exclusao_*` · `conta_exclusoes` | dono | todos | ✅ | DEC-114 · #67 (N-05) |
| 2.17 | Os dados no fim do contrato (e na clínica congelada) | Cláusula 19.2: a pedido; o Jean toca em "Enviar os dados ao e-mail do cadastro" e o 31 manda três planilhas (CSV) ao e-mail do cadastro: as conversas (uma linha por mensagem), a agenda e os pacientes (desde o `sql/093`, DEC-206) | Central `conversas_enviar` (nível 2) › `conversas_envios` › 31 · Chatwoot · Resend | Jean | todos | ✅ (botão na ficha › Ações, `rxsync` #76) | DEC-114, DEC-131 |
| 2.18 | Contatos do Chatwoot de quem sai | No fim do teste ou do contrato, 25 e 31 apagam os contatos da clínica no Chatwoot, menos os protegidos (telefone de paciente de outra clínica ativa, do dono, da equipe ou de outro número do cadastro). | 25, 31 · `rx_chatwoot_contatos_filtrar` | rotina | todos | ✅ | DEC-149 |
| 2.19 | Implantação completa (opcional) | Caixa desmarcada "Quero a Implantação completa" (R$ 999, uma vez só, preço da tabela `precos`); desde a DEC-283, ao escolher o plano no painel (antes, no passo 1 do contratar anterior); cobrada com a primeira cobrança; 1 ano de suporte no WhatsApp (`implantacao_suporte_ate`), que o painel mostra em Conta › Plano e pagamento e a Central na ficha | painel › 24 `assinatura_escolher_plano` · 30 · `cadastro.implantacao_completa` (`sql/083`) | dono, Jean | todos | 🟡 (produção desde a DEC-388; o aviso de pagamento se prova no primeiro pagamento de verdade) | DEC-182, DEC-283 |
| 2.20 | Aceite dos e-mails de novidades | Caixa desmarcada, separada dos Termos; grava quando e o texto visto; a ficha da Central mostra. Saiu com o contratar anterior (DEC-285); o lugar novo, em Conta (DEC-270), ainda não existe: quem já marcou continua gravado | `cadastro.aceite_novidades*` (`sql/083`) | — | — | 🧩 (nenhum e-mail de novidade sai hoje; a caixa em Conta fica para depois, DEC-289) | DEC-183, DEC-270, DEC-289 |
| 2.21 | "Pagamento confirmado" na própria página | Saiu com o contratar anterior (DEC-285): a página perguntava a cada 5 s (até 30 min) e, pago, mostrava "Configurar a assistente agora". O caminho `/link-pagamento` do 30 saiu na DEC-473 | — | — | todos | ❌ (saiu, DEC-285) | #225 item 15, DEC-285 |
| 2.22 | Criar a conta (o cadastro progressivo) | O nome, o e-mail, o WhatsApp da clínica e o aceite único; o código de 6 dígitos no e-mail (15 minutos, limites por e-mail e por IP); com o código certo, a conta nasce "Em teste", sem plano, com o Gestão liberado, o dono e a sessão do painel; sem senha; com a conta criada, o painel abre direto no primeiro acesso, com a sessão só na aba; o e-mail que já tem conta recebe a mesma resposta na tela | 20 `conta_pedir`, `conta_confirmar` · `rx_conta` · `conta_codigos` · Resend · `contratar.html` (o D1 e o D2) | visitante | — | ✅ | DEC-263, DEC-265, DEC-270, DEC-280, DEC-285 |
| 2.23 | Um teste por WhatsApp | O número que já teve teste, que já foi ao ar, que teve os dados apagados ou que é de cliente não começa outro teste ("Não deu para começar um teste novo com este WhatsApp."), sem dizer de quem é | 20 `conta_pedir` · `rx_conta_whatsapp_usado` | visitante | — | ✅ ("Este número já tem uma conta", com "Entrar na conta" e "‹ Usar outro número") | DEC-270, DEC-280, DEC-285 |
| 2.24 | O mínimo da conta nova | (O nome não leva endereço de site, e-mail nem o nome da RXSync, DEC-569.) O nome da clínica, o que atende, o endereço e os horários no lugar do formulário de implantação e, desde a DEC-301, o responsável técnico (o nome, o registro no conselho e a declaração de que aprova o conteúdo, com a data, a hora e a versão; a cláusula 9.2) e, ao cadastro antigo sem o número, o WhatsApp da clínica; a conta passa a "Em implantação" e o próximo passo é conectar o WhatsApp. Desde a DEC-335 (`sql/180`), o responsável técnico e a declaração são opcionais, e a conta vai ao ar sem a aprovação. Desde a DEC-395, também quem atende e a duração da consulta (pelo "salvar" do 24), o mínimo para a assistente oferecer horário | painel › 29 `conta_minimo` · `rx_conta_minimo`; 24 `salvar` | dono | todos | ✅ (o D3 "Sobre a clínica", o primeiro acesso do painel) | DEC-280, DEC-285, DEC-301, DEC-335, DEC-395 |
| 2.25 | O primeiro acesso da conta nova | Ao entrar, o dono da conta criada pelo contratar vê só o passo que falta, sem o resto do painel: "Sobre a clínica" (o mínimo) e "Conectar o WhatsApp" (antes do código, "Qual número vai atender os pacientes?", com o WhatsApp do cadastro como sugestão ou outro número, DEC-310: o código sai para o número escolhido, que vira o WhatsApp da clínica e conta para o teste grátis; o número do Jean e o da Maria são recusados, DEC-314; o código de números no celular, "Copiar o código"; o QR no computador; "Trocar o número", "Pedir um código novo" e "Preciso de ajuda"); com o WhatsApp conectado, "A assistente ainda não está no ar" e "Pondo a assistente no ar…" até o go-live do 23 (passados 10 minutos, o que falta), e só com o go-live "A assistente está no ar" e "Ir para o painel" (DEC-315). O passo vem do servidor (`primeiro_acesso`), nunca do navegador; a equipe e a conta antiga entram no painel de sempre. Desde a DEC-301 (`sql/151`), também quem está no meio do cadastro antigo, no passo em que parou ("Sobre a clínica" antes do onboarding; "Conectar o WhatsApp" depois dele, sem voltar), e o link `/painel/#codigo` abre direto a entrada só com o código | painel › 29 `termos_estado` · `rx_painel_primeiro` (`sql/138`, `sql/151`) · `rx_painel_primeiro_extra` · 23 `qr` (com o `numero`, `rx_conexao_numero`, `sql/157` e `sql/161`), `status`, `qr_nao_veio` | dono | todos | ✅ | DEC-285, DEC-301, DEC-310, DEC-314, DEC-315 |
| 2.25b | As consultas já marcadas antes de ir ao ar | No primeiro acesso, entre "Sobre a clínica" e o número, o passo "Agenda": a pergunta das consultas já marcadas de hoje em diante. Quem tem consultas lança antes (por arquivo .ics ou CSV, uma por uma na Agenda ou por fotos para a equipe lançar, com a faixa "Conectar o WhatsApp" em toda tela); desde a DEC-579, quem quer pode conectar agora, com o agendamento pela assistente desligado até tocar em "Ligar a marcação", em Hoje; quem confirma que a agenda está vazia, ou que já lançou, segue para o número. O "Conectar o WhatsApp" do painel aberto para lançar volta à pergunta. O e-mail da conta criada e o aviso "Teste novo" dizem lançar antes de conectar (`sql/211`) | painel › `primeiro.js`; 24 `agenda_listar` e `salvar` (`func_agendamento`) | dono | todos | ✅ | DEC-395, DEC-579 |
| 2.25c | A conversa de teste antes de conectar | No primeiro acesso, depois de "Sobre a clínica", a tela "Veja a assistente responder": "Testar a assistente" abre a conversa de teste noutra aba, já com os dados da clínica, sem WhatsApp e sem marcar nada; "Agora não" segue. Em "Sobre a clínica", o que a pessoa escreve fica guardado na conta ao sair de cada campo, e o responsável técnico fica numa dobra | painel › `primeiro.js`; 23 `testar`; 24 `salvar` | dono | todos | ✅ | DEC-580 |
| 2.25a | O próximo passo em contexto | Até o go-live e no teste, os "Primeiros passos" do Hoje mostram uma linha "Próximo passo" com o primeiro assunto que falta, na ordem do plano: atendimentos e valores, convênios, quem atende, regras de agendamento, perguntas frequentes, jeito de falar, contatos de urgência e (só o dono) o sistema que vocês usam; um toque leva à tela onde ele vive | painel › Hoje (`06_hoje.js`) | dono e equipe | todos | ✅ | DEC-301 |
| 2.26 | Programa de indicação | Cada clínica pagante com um código e um link de indicação; quem é indicado ganha 15% de desconto na primeira mensalidade (o 30 muda o valor da primeira cobrança no Asaas); quem indica ganha 1 mês grátis 7 dias depois do pagamento confirmado do indicado, acumulando (o 31 remove a próxima mensalidade pendente da assinatura dela, pela fila `central_pedidos_asaas`); a autoindicação vai para o Jean conferir; a linha nova em Conta no painel, o Financeiro e o Hoje na Central e o e-mail a quem ganhou o mês. Desenho em `docs/front/indicacao.md`, aprovado pelo Jean em 07/12/2026 com as respostas às Q-IND-1 a Q-IND-19 (DEC-297). Saíram a parte 1 (a tabela, o código de cada clínica que já pagou e a Central: Financeiro › "Ver as indicações", o "Vale" e o "Não vale", o Hoje e a ficha), a parte 2 (os 15% pela fila do 31, o pagamento no 30 e a rodada do dia que remove a mensalidade do mês grátis; o Pix combinado e o anual à vista de quem indicou vão para conferir) e a parte 3 (o código no criar a conta, a conferência no pagar, Conta › Indicar uma clínica, o mês grátis em Plano e pagamento, a linha do contratar, os Termos v13 e a Política v32); a parte 4 ligou o programa (a chave `indicacao_ligada` a SIM, `sql/236`, e a linha dos 15% no contratar, DEC-427); no caso de abuso, o Jean tira uma clínica do programa na ficha da Central (o link dela não vale e ela não ganha meses novos; o que já ganhou fica; `sql/237`, DEC-428); a parte 5 avisa por e-mail a clínica que ganhou o mês, um por mês ganho, com o texto da forma de pagar dela (`sql/255`, DEC-454) | 04 · 20 · 24 · 30 · 31 · `indicacoes`, `indicacao_fora`, `indicacao_emails` (`sql/147` a `sql/149`, `sql/236`, `sql/237`, `sql/255`) | dono, visitante, Jean, rotina | todos | ✅ | DEC-287, DEC-297, DEC-298, DEC-299, DEC-427, DEC-428, DEC-454 |

### 3. Painel da clínica (`/painel/`, DEC-156; a página do painel antigo saiu na DEC-213)

Em negrito, no começo do "O que faz", o lugar no painel novo (conferido no código em 26/10/2026; os nomes do painel antigo estão no [painel-novo.md](painel-novo.md), seção 2, e a busca do painel acha os dois).

**Entrada, conta e equipe** (workflow 29, `rx_painel*`)

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 3.01 | Entrar com e-mail, senha e código | Código de 6 dígitos no e-mail; 5 erros por IP bloqueiam 15 min; o limite de códigos segue quem pede | 29 `entrar`, `entrar_codigo` | dono, equipe | todos | ✅ | DEC-097, DEC-573 |
| 3.01a | Entrar só com o e-mail e o código | Sem senha (a conta nova nasce sem ela); o e-mail sem painel recebe a mesma resposta e conta como erro; o "Lembrar este aparelho" vale também sem senha | 29 `entrar_email`, `entrar_codigo` · `rx_painel_preparar` | dono, equipe com senha | todos | ✅ (na entrada do painel, "Entrar só com um código no e-mail") | DEC-270, DEC-280, DEC-285 |
| 3.02 | Criar senha / Esqueci a senha | Pelo e-mail digitado; a primeira do dono troca a chave interna da clínica | 29 `senha_pedir`, `senha_nova` | dono, equipe | todos | ✅ | DEC-097 |
| 3.03 | Lembrar este aparelho | Lembrança que muda a cada uso; 30 dias sem uso, 90 no máximo | 29 `retomar`, `lembranca_usada` · `painel_aparelhos` | dono, equipe | todos | ✅ | DEC-097 |
| 3.04 | ~~Link de antes, com `?t=`~~ | Saiu no `sql/100` (DEC-212): o painel só abre pela sessão (e-mail, senha e código). Quem chega com um `?t=` vê a entrada normal (o `?t=` não é lido); a página do painel antigo, o aviso do link e as assinaturas antigas das funções saíram no `sql/101` (DEC-213) | 24, 12, 13, 23, 32 (`rx_painel_token`, só a sessão) | — | todos | ⛔ (saiu) | DEC-097, DEC-137, DEC-159, DEC-212, DEC-213 · #268 |
| 3.05 | Termos atualizados | "Li e aceito" da versão mais nova (desde a DEC-290, sem chave: a faixa aparece desde a publicação: sem o aviso por e-mail daquela clínica, diz que a versão nova está disponível para aceite; depois dele, mostra a data dela, o envio mais 30 dias; quem já aceitou a mais nova não fica pendente); aceite tácito no primeiro uso depois dessa data (cláusula 20.4). Antes da DEC-290, a data era a da chave de cada versão na Central (da `termos_v7` à `termos_v12`). | 29 `termos_estado`, `termos_aceitar` · `aceites_documentos`, `termos_avisos` | dono | todos | ✅ | DEC-107, DEC-113, DEC-142, DEC-150, DEC-290 |
| 3.05a | Aviso de 30 dias dos Termos | O e-mail às clínicas com conta quando sai uma versão nova dos Termos. O Jean manda à mão e registra o envio com a `rx_termos_aviso_manual` (DEC-501); sem o registro, os 30 dias não contam. O automático está desligado (`termos_aviso_automatico` em NAO); ligado (DEC-290): o 25, de hora em hora, das 8h às 20h, até 40 por rodada, com a data de cada uma (o envio mais 30 dias), o que muda e o link; um por clínica e por versão, mesmo com duas rodadas ao mesmo tempo (a trava e a chave de idempotência do Resend); só conta com o id do Resend (a prova da cláusula 20, `termos_avisos`); a falha tenta de novo e, na terceira, avisa a equipe em Clientes; a clínica sem e-mail válido avisa a equipe uma vez. | 25 · `termos_versoes`, `termos_avisos` · Resend | Jean | todos | ✅ | DEC-290, DEC-501 |
| 3.05b | Aceite dos Termos v14 por WhatsApp | O "ok" da clínica na conversa com o Jean, com o link da v14, vale como o aceite; o `sql/169` grava a clínica, a hora do ok (ao minuto, no fim dele) e o contexto "WhatsApp, confirmado pelo Jean"; com ele, a clínica não recebe o aviso de 30 dias (desde a DEC-332, o aceite não muda mais a IA) (o e-mail do aviso segue o canal oficial; o WhatsApp é um a mais) | `sql/169` | Jean | as clínicas da lista | ✅ (uma vez) | DEC-322 |
| 3.06 | Equipe | **Conta › Pessoas › Equipe.** Convidar (7 dias), listar e remover até 3 pessoas; quem sai é apagado em 30 dias; o assunto do convite é fixo (DEC-569) | 29 `equipe_*` · `painel_usuarios` | dono | todos | ✅ | DEC-115, DEC-134 |
| 3.07 | O que só o dono faz | Conferido no banco (`rx_painel_acao_nivel`, `rx_painel_pode`) | 12, 23, 24, 29, 32 | — | todos | ✅ | DEC-115 |
| 3.08 | Baixar meus dados | **Conta › Dados e contrato › Baixar meus dados.** Agenda e pacientes em CSV, páginas de 2.000 | 29 `dados_exportar` | dono | todos | ✅ (também nos 15 dias do fim do contrato) | DEC-114, DEC-131 |
| 3.09 | Sair (e esquecer o aparelho) | — | 29 `sair` | dono, equipe | todos | ✅ | — |
| 3.10 | Registro das ações do painel | O nome da ação, a tela e, no salvar que gravou, os campos que mudaram (o valor só nos ajustes que não são dado pessoal; DEC-419, DEC-426), quem, IP; 12 meses | `painel_registro` (`rx_painel_acao`) | — | todos | ✅ (o dono vê em Conta › Pessoas › Acessos recentes; a RXSync, na ficha › Acessos recentes, antes "Histórico do painel", 3.62) | #102 (fechada); DEC-419, DEC-426 |

**Hoje e Agenda** (workflow 24, salvo indicação)

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 3.11 | Hoje | **Hoje.** O bloco "WhatsApp da clínica" no alto, sempre (DEC-352: conectado, caiu com "Reconectar", reconectando com o código no bloco, voltou e nunca conectou), "Precisa de você" (quem pediu uma pessoa ou teve urgência nas últimas 48 horas, com "Resolvido", S3; o chamado só do arquivo que ela não lê ou da IA sem resposta diz "Esperando a equipe", DEC-493; consultas novas, não pagas, sem telefone, DEC-329, sem lembrete, DEC-470, documentos), as consultas de hoje, amanhã e 3 números do mês com "Ver resultados" | `agenda_listar`, `agenda_documentos`, `agenda_chamados`, `agenda_chamado_resolver`; `conta.whatsapp_estado` do `abrir` | dono, equipe | todos | ✅ | DEC-171, DEC-352 |
| 3.12 | Pedir ajuda para configurar (a agenda) | **Agenda › Ajustes da agenda (fim do índice).** Avisa a RXSync (Suporte); desde o `sql/071` (S9), o pedido dos últimos 30 dias aparece também num aviso no alto da ficha da clínica, na Central | `salvar` com `pedir_ajuda_agendamento` | dono, equipe | todos | ✅ | — |
| 3.13 | Agenda: consultas em lista e calendário | **Agenda, visão Consultas.** Lista, Dia, Semana e Mês; filtros Novas, Próximas, Passadas, Canceladas, "Não pagas" e "Sem telefone" (só com alguma, DEC-329); filtro por médico | `agenda_listar` | dono, equipe | todos | ✅ | DEC-091 |
| 3.14 | Nova consulta / editar (remarcar); Bloquear horário | **Agenda › Nova consulta e Agenda › ⋯ › Bloquear horário.** Confere grade, conflito e médico; acha ou cria o paciente; o bloqueio é uma consulta `BLOQUEIO` | `agenda_criar`, `agenda_editar` | dono, equipe | todos | ✅ | DEC-104 |
| 3.14a | Arrastar para remarcar | **Agenda, nas visões Dia e Semana** (computador e iPad; no iPad, segurar meio segundo): arrastar a consulta futura para um horário livre (de 15 em 15 minutos, os livres marcados); ao soltar, a janela com o "de", o "para" e o "Avisar o paciente no WhatsApp" marcado; depois, "Desfazer" por 1 minuto antes de o aviso sair. No celular, o "Remarcar" da folha da consulta mostra os horários livres a um toque. Com o Reservio, confere lá ao soltar, sem "Desfazer". O bloqueio não arrasta | painel › Agenda; o 24 (`agenda_editar` com `avisar_paciente` e `desfazer_aviso`, o aviso 1 minuto depois; `agenda_livres`, os horários livres; `agenda_aviso_previa`, o texto antes de gravar); o 12 (`horarios`) com o Reservio; `remarcacao_avisos` (`sql/200`) | dono e equipe | todos | ✅ concluída: o servidor (DEC-366) e o painel (DEC-369) ([desenho](../front/arrastar-remarcar.md)) | DEC-363, DEC-366, DEC-369 |
| 3.15 | Enviar link de pagamento (nova consulta e "Enviar link agora") | Com trava contra envio duplo; se o link não sai (sem conversa ou o Asaas recusou), a trava solta na hora (`rx_pagamento_equipe_soltar`) | `agenda_criar` + `enviar_link`, `agenda_pagamento_enviar` | dono, equipe | todos | 🔘 (`func_pagamento_link`) | DEC-099 |
| 3.16 | Marcar como vista / paga | **A consulta (abrir marca como vista; "Marcar como não vista" desfaz).** | `agenda_visto`, `agenda_visto_desfazer` (`sql/066`), `agenda_pago` | dono, equipe | todos | ✅ | DEC-091, DEC-170 |
| 3.17 | Cancelar, desfazer o cancelamento, excluir, excluir canceladas | **A consulta; na Agenda, o filtro Canceladas.** A janela pode avisar o paciente (caixa desmarcada, com o texto; DEC-600) ou traz o WhatsApp dele (DEC-596). O cancelamento vira vaga para a fila e pode levar um motivo (opcional, lista curta e "outro", `sql/075`); "Desfazer o cancelamento" só com o horário livre, no futuro e sem a vaga oferecida (`sql/066`) | `agenda_cancelar`, `agenda_cancelar_desfazer`, `agenda_excluir*` | dono, equipe | todos | ✅ | DEC-170 |
| 3.16b | Ver a conversa da consulta | **A consulta › "Ver a conversa".** Só leitura: as últimas 20 mensagens com a assistente e a equipe, lidas no Chatwoot na hora (sem cópia no banco), sem as notas internas e só da caixa da clínica | `agenda_conversa` (24, `sql/077`) | dono, equipe | todos | ✅ | — |
| 3.17b | "Chegou" e "Faltou" | **A consulta que já começou.** Um toque; marcado, "Desmarcar". Nada vai ao paciente. Quem faltou não recebe a pesquisa nem o convite do Google, e a falta não conta para o retorno (DEC-595). Libera a taxa de faltas em Resultados | `agenda_comparecimento` (`sql/075`) | dono, equipe | todos | ✅ | — |
| 3.17c | Quem não confirmou e "Confirmou" | **Hoje, a linha de amanhã; na Agenda, o filtro Sem confirmar.** As consultas de amanhã sem confirmação, com o WhatsApp do paciente e "Confirmou" num toque. Nada vai ao paciente | 24 `agenda_presenca` · `sql/361` | dono, equipe | todos | 🔘 | DEC-597 |
| 3.18 | Exportar para Google Agenda, Outlook ou iPhone | **Agenda › ⋯ Mais.** Arquivo montado no aparelho | `agenda_listar` | dono, equipe | todos | ✅ | — |
| 3.19 | Horários de atendimento (a grade da clínica) | **Agenda › Ajustes da agenda › Horários de atendimento.** | `agenda_grade_listar`, `agenda_grade_salvar` | dono, equipe | todos | ✅ | — |
| 3.20 | Regras da agenda | **Agenda › Ajustes da agenda › Regras da agenda.** Duração, intervalo, antecedência, janela, fuso | `salvar` | dono, equipe | todos | ✅ | DEC-122 |
| 3.21 | Agrupar pacientes | **Agenda › Ajustes da agenda › Regras da agenda.** Oferece primeiro os horários colados | `salvar` (`func_empilhamento`) | dono, equipe | Gestão | 🔘 | DEC-023 |
| 3.22 | Médicos (e a chave "Agenda por médico") | **Agenda › Ajustes da agenda › Médicos e tipos.** Listar, criar, renomear, ligar/desligar, "paga no consultório" | `agenda_medico_*` | dono, equipe | Gestão | 🔘 (`func_medicos`) | DEC-103 |
| 3.23 | Tipos de consulta | **Agenda › Ajustes da agenda › Médicos e tipos.** Duração, retorno, link e valor do tipo | `agenda_tipo_*` | dono, equipe | Gestão | 🔘 | DEC-092 |
| 3.24 | Grade de cada médico | **Agenda › Ajustes da agenda › Médicos e tipos.** | `agenda_grade_medico_salvar` | dono, equipe | Gestão | 🔘 | — |
| 3.25 | Perguntas antes de agendar | **Agenda › Ajustes da agenda › Perguntas antes de agendar (chave no topo).** Criar, editar, ativar; com o Reservio, a chave "Também com o Reservio" e a pergunta de um serviço de lá (DEC-381, DEC-383) | `agenda_preconsulta_listar`, `agenda_pergunta_*` | dono, equipe | Gestão | 🔘 (`func_preconsulta`, `func_preconsulta_reservio`) | — |
| 3.26 | Feriados | **Agenda › Ajustes da agenda › Feriados.** A chave "Não atender em feriados" (uma chave só desde o `sql/072`, S12: o `func_feriados` do cadastro); estado e cidade, facultativos, exceções | `agenda_feriados_*` · `feriados_*`, `assets/municipios/` | dono, equipe | todos | ✅ | — |
| 3.27 | Link de agendamento do sistema da clínica | **Agenda › Ajustes da agenda › Integração e planilhas.** A IA manda o link em vez de marcar | `salvar` (`link_agendamento*`) | dono, equipe | todos | 🔘 | Anexo I, item 6 |
| 3.28 | Receber dos pacientes: "Como a clínica recebe" (Meus links de pagamento ou Asaas da clínica), link geral, frase, no lembrete, valor padrão (só no Asaas) e o link (ou o valor) de cada tipo de consulta | **Agenda › Ajustes da agenda › Receber dos pacientes.** O tipo abre "Editar tipo de consulta" (DEC-197) | `salvar` | dono, equipe | todos | 🔘 (`func_pagamento_link`) | DEC-091, DEC-092 |
| 3.29 | Asaas da clínica | **Agenda › Ajustes da agenda › Receber dos pacientes.** Situação, conectar (chave + aceite) e desconectar. A chave é conferida toda semana; recusada, a Central recebe um aviso e a clínica no ar com o link ligado, um e-mail (DEC-515) | 32 `/pagamento-clinica` e rotina · `integracoes_pagamento` | dono (conectar), equipe (ver) | todos | ✅ | DEC-092 · #94, #169 |
| 3.30 | Lista de espera | **Agenda, visão Lista de espera.** Ver a fila | `agenda_fila` | dono, equipe | Gestão | 🔘 (`func_fila`) | — |
| 3.31 | Documentos | **Agenda, visão Documentos.** Ver e excluir documentos lidos | `agenda_documentos`, `agenda_documento_excluir` | dono, equipe | Gestão | 🔘 (`func_documentos`) | — |
| 3.32 | Importar a agenda (planilha ou arquivo .ics) | **Agenda › Ajustes da agenda › Integração e planilhas.** Prévia, lotes de 500, lembrete das futuras, relatório. O arquivo .ics do Google Agenda (o .zip pede para abrir), do Outlook ou do Calendário do Mac, lido no aparelho (sem ligar a conta do Google): as colunas já são conhecidas, o título vira o nome, o telefone vem do título (ou o celular da descrição e do local; o número repetido em nomes diferentes é descartado); a consulta sem telefone entra sem lembrete, também da planilha (a coluna do telefone é opcional, DEC-329), e a prévia diz quantas e onde completar; com o telefone, o lembrete vale se a importação foi com "Mandar lembrete" | `agenda_importar` (sistema `ics`, `sql/174`; sem telefone também da planilha, `sql/175`) | dono, equipe | todos | ✅ | DEC-093, DEC-328, DEC-329 · #168 (parte G) |
| 3.33 | Importações da agenda | **Agenda › Ajustes da agenda › Integração e planilhas.** Ver e desfazer em 7 dias | `agenda_importacoes`, `agenda_importacao_desfazer` | dono, equipe | todos | ✅ | DEC-093 |
| 3.34 | Integração com o Reservio | **Agenda › Ajustes da agenda › Integração e planilhas › Reservio.** Conectar em 2 passos (o token e o ID do negócio opcional; depois os serviços; um negócio por clínica; a clínica de teste só com a confirmação; os outros sistemas ficam na linha "Link de agendamento do seu sistema"), marcar os serviços que a assistente oferece com o "quando usar" e o convênio, profissional (cada campo salva ao sair), "Sincronizar agora" e "Como funciona" no ⋯, desconectar. O que fazer no Reservio fica em Hoje ("Precisa de você") e no "Filtro" da Agenda, com "Já fiz" e "Desfazer"; a Nova consulta só oferece os horários livres do Reservio, com o serviço dele obrigatório | 12 `/integracao-agenda`; 24 | dono, equipe | todos | 🔘 (`func_reservio`) | DEC-100, DEC-116, DEC-173, DEC-197, DEC-248 · #220, #223 |
| 3.34a | Nova consulta e Remarcar com o Reservio | **Agenda › Nova consulta.** O serviço do Reservio e os horários livres dele, com o profissional; o 24 leva ao Reservio na hora e, se o Reservio recusar, mostra o motivo e outros horários | 12 `horarios`, 24 → 12 | dono, equipe | todos | 🔘 (`func_reservio`) | DEC-173 |

**Pacientes** (`rx_paciente_painel`)

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 3.35 | Lista e busca | **Pacientes.** Nome, telefone ou código | `paciente_listar` | dono, equipe | Gestão (Essencial vê a vitrine) | ✅ | DEC-040 |
| 3.36 | Paciente (ficha), criar e editar | **Pacientes › (o paciente); "+ Novo paciente".** Recusa duplicado | `paciente_ver`, `paciente_salvar` | dono, equipe | Gestão | ✅ | DEC-036 |
| 3.37 | Não contatar / voltar a receber | **Pacientes › (o paciente).** | `paciente_nao_contatar` | dono, equipe | Gestão | ✅ | DEC-024 |
| 3.38 | Juntar pacientes | **Pacientes › (o paciente).** Avisa `paciente_juntado` ao Enterprise | `paciente_juntar` | dono, equipe | Gestão | ✅ | DEC-036 |
| 3.39 | Excluir a pedido do titular | **Pacientes › (o paciente) (no fim).** Anonimiza as passadas; apaga também os chamados de "Precisa de você" do telefone dele (`sql/069`); fica a prova | `paciente_excluir` · `pacientes_exclusoes` | dono, equipe | Gestão | ✅ | DEC-037, DEC-105 · #158 (S-07) |
| 3.40 | Possíveis duplicados | **Pacientes › Organizar.** Grupos pelo nome sem acento | `paciente_duplicados` | dono, equipe | Gestão | ✅ | DEC-035 |
| 3.41 | Importar pacientes (planilha) | **Pacientes › Organizar.** Prévia e lotes de 500 | `paciente_importar` | dono, equipe | Gestão | ✅ | DEC-040 · #168 (parte G) |
| 3.42 | Importações de pacientes | **Pacientes › Organizar.** Ver e desfazer em 7 dias | `paciente_importacoes`, `paciente_importacao_desfazer` | dono, equipe | Gestão | ✅ | DEC-040 |

**Assistente (configurações da IA)** (`salvar` do 24, pela `rx_painel_cadastro_gravar`)

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 3.43 | Sua clínica | **Assistente › O que ela sabe.** Nome, apresentação, serviços, o que não faz, profissionais, endereço | `salvar` | dono, equipe | todos | ✅ | — |
| 3.44 | Jeito de conversar | **Assistente › Como ela fala.** Saudação, tom, horários, fora do horário, link da política da clínica | `salvar` | dono, equipe | todos | ✅ | — |
| 3.45 | Valores, convênios e regras | **Assistente › O que ela sabe.** | `salvar` | dono, equipe | todos | ✅ | — |
| 3.46 | Urgência e equipe | **Assistente › O que ela pode fazer.** Gatilhos, resposta, telefone, WhatsApp de avisos, pausa quando a equipe responde | `salvar` | dono, equipe | todos | ✅ | DEC-123 |
| 3.47 | Mensagens automáticas | **Assistente › Como ela fala.** Lembretes, pesquisa e link do Google (a retomada saiu, DEC-272) | `salvar` | dono, equipe | todos (pesquisa: Gestão) | ✅ | DEC-025, DEC-026 |
| 3.48 | O que ela faz (antes "Funções da assistente") | Assistente › O que ela pode fazer › O que ela faz: os `func_*` com o estado (os que têm o que configurar ligam na página deles), prazos de retorno, reativação, limite por dia | `salvar` | dono, equipe | todos/Gestão | ✅ | DEC-012, DEC-023 |
| 3.49 | Limites | **Assistente › Como ela fala.** Assuntos evitados, palavras proibidas, números sem IA (até 3.000 letras, uns 200 números, desde a DEC-220) | `salvar` | dono, equipe | todos | ✅ | DEC-034, DEC-220 |
| 3.50 | Informações extras | **Assistente › O que ela sabe.** 500 / 2.000 / 10.000 letras | `salvar` (`catalogo_de_vendas`) | dono, equipe | por plano | ✅ | DEC-063 |
| 3.51 | Nota mínima da pesquisa | Coluna `pesquisa_nota_minima` (padrão 9) | — (sem campo) | — | Gestão | 🧩 (decisão D3) | painel.md ponto 2 |
| 3.52 | Testar a assistente | **No topo do Assistente.** Salva o pendente e abre a folha do teste ("Abrir o teste"). Roda em paralelo, com a mesma configuração: os pacientes seguem atendidos no WhatsApp, sem confirmação e sem "Voltar"; no teste, nada é gravado na agenda, na fila nem no Reservio (DEC-352) | 23 `testar`; 10 (a caixa do teste) | dono, equipe | todos | ✅ | DEC-351, DEC-352 |
| 3.52a | Testar antes de conectar | Quem nunca conectou o WhatsApp testa; Hoje mostra o bloco "Falta conectar o WhatsApp" com "Conectar o WhatsApp" e "Testar a assistente" (DEC-352: o teste roda em paralelo para todos) | painel `03_casca.js`, `10_assistente.js`; 23 `testar` | dono, equipe | todos | ✅ | #225, DEC-352 |
| 3.53 | Conectado ou desconectado, sem botão (era "Pausar a assistente") | **No alto do painel, só o estado: "Conectado, a assistente está respondendo" ou "Desconectado, a assistente parou"; pausada pela Central, o cartão "A assistente está pausada" em Hoje e em Conta › WhatsApp da clínica, sem botão.** Desde a DEC-334, o painel não pausa nem retoma: desconectou, para; reconectou, volta sozinha (DEC-331); a pausa de propósito (a pedido, suspensão, cobrança, fim do teste) é só da Central, que também a desfaz | 29 `assistente_estado` (`pausa_motivo`) · `cadastro.ativo`, `pausa_conexao_em`, `pausa_central_em`, `pausa_pedido_em` · `rx_painel_pausa` (`sql/180`) | dono, equipe | todos | ✅ | DEC-136, DEC-156, DEC-317, DEC-331, DEC-334 |
| 3.62 | Acessos recentes | **Conta › Pessoas › Acessos recentes (Central: ficha › Acessos recentes).** O que aconteceu no painel (quem, quando, aparelho), sem o IP; a Central vê com o IP | 29 `acessos_recentes`; Central `cliente_painel_historico` · `painel_registro` | dono; Jean | todos | ✅ (Conta › Acessos recentes; ficha › Histórico do painel, `rxsync` #76) | DEC-136 |
| 3.63 | Editar as perguntas frequentes (FAQ) depois do onboarding | **Assistente › O que ela sabe › Perguntas frequentes.** A lista das perguntas e cada uma numa folha (molde H, desde a DEC-187, no arquivo à parte `painel/faq.js`): mudar, remover e adicionar, e salvar a lista inteira de uma vez; até 20 perguntas, com 200 letras na pergunta e 800 na resposta (os do onboarding). A que sai fica vazia (o 10 ignora); as perguntas antigas sem o marcador só a RXSync muda | `faq_listar`, `faq_salvar` (24, `sql/076`) | dono, equipe | todos | ✅ | DEC-156 |

**Resultados e Conta**

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 3.54 | Resultados | **Hoje › "Ver resultados".** Abre com 4 respostas e o gráfico por dia; o resto, em dobras (DEC-603). Conversas, 1ª resposta, consultas pela IA e equipe, taxa, confirmações (só das que receberam o lembrete, DEC-470), cancelamentos, taxa de faltas (`sql/075`), fila, uso | `indicadores` (24 + relatório do Chatwoot) | dono, equipe | todos (fila: Gestão; pesquisa: recurso pesquisa) | ✅ | DEC-093, DEC-139 |
| 3.55 | Avaliações | **Resultados.** Notas e comentários | `agenda_avaliacoes` | dono, equipe | Gestão | 🔘 (`pesquisa_ativa`) | DEC-025 |
| 3.56 | Plano e pagamento | **Conta › Assinatura e WhatsApp › Plano e pagamento.** Plano, valor, situação e cobranças; trocar plano; pagar o teste; pedidos; desistir do cancelamento | `assinatura_*` (24 → Asaas, 30) | dono | todos | 🟡 (produção desde a DEC-388; o aviso de pagamento se prova no primeiro pagamento de verdade) | DEC-102 |
| 3.56a | Escolher o plano (o pagar do cadastro progressivo) | **Conta › Plano e pagamento › "Escolher o plano".** Só a conta em teste sem plano, já no ar: o plano, o ciclo, o CPF ou CNPJ (a razão social e o endereço pela consulta pública), o nome, o CEP, o número e a Implantação completa; "Ir para o pagamento" grava e pede a cobrança ao 30, com o vencimento no último dia do teste; o link vai ao e-mail da conta. Antes do botão, o resumo do contrato (DEC-302): prazo e cancelamento conforme o ciclo, os 7 dias para desistir, a Implantação completa e a franquia que o 24 manda, o que a assistente não faz e o link para os Termos. O 25 manda escolher o plano no aviso e no fim do teste | `assinatura_escolher_plano` (24 → `rx_conta_pagar`, `sql/137` → 30 → Asaas) · BrasilAPI (navegador) | dono | todos | 🟡 (produção desde a DEC-388; o aviso de pagamento se prova no primeiro pagamento de verdade) | DEC-283, DEC-302 |
| 3.56a | WhatsApp desconectado | **Faixa no alto de todas as telas:** "WhatsApp desconectado: a assistente não está respondendo." com o botão "Reconectar", que leva ao bloco "WhatsApp da clínica" de Hoje já pedindo o código (DEC-251, DEC-352; em Hoje não há faixa: o bloco é o aviso; o dono e a equipe reconectam o mesmo número). Aparece quando a vigia do 23 confirma a queda, também com o teste aberto (DEC-351), ou quando o "Voltar a atender no WhatsApp" encontra o WhatsApp desconectado (DEC-351). Quando o próprio WhatsApp desfez o aparelho (DEC-257), o texto é "WhatsApp desconectado pelo WhatsApp: precisa reconectar para a assistente voltar a responder."; some quando a conexão volta (ao abrir o painel ou ao reconectar pela tela). Para a equipe, sem o botão e com "Avise o dono da conta." | 24 `abrir` (`conta.whatsapp_desconectado`) · `painel/fonte/03_casca.js` · teste `painel_whatsapp_pix.mjs` | dono, equipe | todos | ✅ | DEC-223 |
| 3.57 | WhatsApp da clínica | **Conta › Assinatura e WhatsApp › WhatsApp da clínica.** Reconectar (o código direto, também com a conexão travada, que o 23 desfaz antes; no celular da clínica, o código de números, de 8 letras e números; sem o código em uns 45 segundos, a tela avisa a RXSync e diz à clínica o que fazer), testar, voltar ao WhatsApp; trocar o número só pelo dono com a sessão do painel, depois do go-live: antes e depois do go-live, o número conectado tem de ser o da clínica (antes, o escolhido no painel); outro número é desconectado e nada muda no cadastro, também pelo link de conexão do e-mail (DEC-355); o dono recebe o e-mail "Outro número apareceu conectado" também quando só o ciclo de 5 minutos do go-live o desconecta, uma vez por ocorrência (DEC-359) | 23 `qr`, `status`, `qr_nao_veio`, `testar`, `whatsapp` | dono (QR), equipe (testar) | todos | ✅ | DEC-097, DEC-243, DEC-251, DEC-355, DEC-359 |
| 3.58 | Contato e responsável técnico | **Conta › Dados e contrato.** E-mail, telefones, responsável técnico, "quem atende" | `salvar` | dono | todos | ✅ (e-mail conferido, telefones só com dígitos) | DEC-115, DEC-139 |
| 3.59 | Assistente de gestão (configuração) | **Conta › Pessoas › Assistente de gestão.** Ligar e "Pode fazer alterações" em todos os planos, ligados nas contas novas (o padrão das colunas, `sql/173`); números autorizados e resumo do dia só com o `assistente_dono` (trava do plano nos outros); o limite de perguntas do plano escrito embaixo; embaixo dos números, "Como chamar pelo WhatsApp", com o nome da clínica (DEC-498) | `salvar` (o 24 confere o `assistente_painel`) | dono | todos (WhatsApp e resumo: Gestão) | 🔘 | DEC-115, DEC-326 |
| 3.60 | Dados do contrato | **Conta › Dados e contrato.** Só leitura | `abrir` | dono, equipe | todos | ✅ | — |
| 3.61 | Chat do assistente de gestão | **O balão do assistente, no canto de baixo de todas as telas** (no celular só o desenho, ao lado da ação fixa, que encolhe; do iPad em diante com o nome; some com a conversa aberta e com o teclado; o número das respostas que chegaram com a conversa fechada). A conversa: as sugestões do plano, sem o WhatsApp nem os documentos no Essencial; o "Desfazer" no "O que mudou" (5.11). Ver a seção 5 | 13 `/assistente-dono` | dono, equipe | todos | 🔘 | DEC-119, DEC-326, DEC-498 |
| 3.61a | Apresentação do assistente | **No primeiro toque no balão.** 3 passos ("Pular" em todos): o que ele faz; um exemplo simples, um médio e um mais completo, só do que o plano tem (tocar começa a conversa com ele); nada muda sem o "sim", com o "Desfazer". A marca é a do tour, por pessoa (`painel_usuarios.tour`, chave `assistente_gestao`, `sql/081`); "Como funciona", no alto da conversa, e "Rever o tour", em Conta, mostram de novo | 29 `tour_ler` e `tour_marcar` | dono, equipe | todos | ✅ | DEC-326 |
| 3.64 | O que mudou no painel | Conta › Ajuda: onde ficou cada coisa do painel antigo; a busca acha | só a página (nada do servidor) | dono, equipe | todos | ✅ | DEC-156 |
| 3.65 | Adicionar à Tela de Início | Manifest próprio do painel ("RXSync", branco, ícones de 192 e 512 px), favicon e ícone de 180 px. Aberto como app no iPhone, nada fica embaixo da barra de baixo nem do entalhe com o celular deitado (`rxsync` #91, 27/10/2026) | só a página | dono, equipe | todos | ✅ | DEC-156 |
| 3.66 | Tour guiado (por tarefa) | **Na primeira vez em cada tela de uma tarefa do primeiro dia: Hoje, Conta › WhatsApp da clínica, Agenda › Ajustes da agenda › Horários de atendimento, Assistente › Mensagens automáticas, Assistente, Agenda e Conta › Pessoas › Equipe; "Rever o tour" em Conta › Ajuda.** 9 paradas, cada uma com o que fazer, ligadas aos "Primeiros passos"; "Continuar", "Ver depois" e "Pular"; o estado fica por pessoa no servidor | `painel/tour.js` · 29 `tour_ler`, `tour_marcar` · `painel_usuarios.tour` (`sql/081`) | dono, equipe | todos | ✅ | DEC-178, DEC-191 |
| 3.67 | Instalar o painel e ativar as notificações | **Hoje, uma linha nos primeiros passos ou no bloco "Neste aparelho", no fim (auditoria de 01/11/2026):** no navegador, "Instalar o painel" (a folha com o passo a passo no iPad e no iPhone); no app instalado, "Ativar notificações" de "Precisa de você"; "Agora não" por 30 dias | `painel/app.js`, `painel/sw.js` · 29 `push_chave`, `push_inscrever` · `painel_push` (`sql/082`) | dono, equipe | todos | ✅ | DEC-178, DEC-181 |
| 3.68 | Testar antes de conectar o WhatsApp | **Hoje, bloco "WhatsApp da clínica" ("Falta conectar o WhatsApp"), botão "Testar a assistente".** Abre a folha do teste ("Abrir o teste"), sem tirar nada do ar | 23 `testar` | dono | todos | ✅ | #225 item 22 |

### 4. Atendimento ao paciente (WhatsApp, Chatwoot, workflows 10 a 14)

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 4.01 | Receber a mensagem (webhook assinado) | Confere a assinatura do Chatwoot no banco; modo observar ou recusar | 10 "Conferir assinatura", `rx_chatwoot_assinatura` | rotina | todos | ✅ (em `recusar` desde 24/10/2026; conferir em 25/10, J-02c) | DEC-119, DEC-142 |
| 4.01a | Grupos, status e canais ignorados | A assistente nunca responde grupo, status nem canal: a instância ignora grupos (23) e o 10 descarta o que passar | 10 "Mensagem nova do paciente?", 23 "Criar instância" e "Ignorar grupos na instância" | — | todos | ✅ | DEC-176 · #224 |
| 4.02 | Responder com IA | A IA com cadastro, nicho, FAQ, histórico, pacientes e ferramentas, pelo 08: o Claude Sonnet 5.5 (o 5.6 com a chave `ia_nova`, DEC-492; com o cache), com o outro dos dois de reserva (DEC-321, DEC-606) | 10 "Montar as instruções" → "Perguntar à IA" (08) → "Agente IA" | paciente | todos | ✅ | DEC-018, DEC-321, DEC-332, DEC-492, DEC-606 |
| 4.02b | IA no Claude, com reserva | Se o modelo falhar, o outro modelo do Claude responde a mesma mensagem. Sem crédito ou com a chave recusada, sai o aviso "O Claude parou de responder" uma vez, a equipe da clínica recebe o "Precisa de você", e cada mensagem nova tenta de novo; o 09 confere de hora em hora e avisa a volta; o consumo com o cache na `ia_uso` | 08, 09, `rx_ia_escolher`, `ia_uso` | rotina | todos | ✅ | DEC-321, DEC-606 |
| 4.02a | Conversa natural | Como uma recepcionista no WhatsApp: a apresentação ("Oi, aqui é a Rúbia, do atendimento automático da [clínica]", DEC-602, com o nome da saudação e o tom do cadastro) na primeira resposta de cada conversa (o primeiro contato ou 12 horas sem mensagem, calculado no código; entra pronta se a IA não disser); ao cumprimento, cumprimenta de volta e pergunta como pode ajudar, sem "Entendi" vazio; até 3 balões curtos, 2 segundos entre eles; uma pergunta por vez, depois das respostas; responde ao que a pessoa perguntou, na ordem dela, sem pular nem repetir, e a apresentação uma vez só, no começo (a sequência lógica, conferida no código); a pergunta ou a frase repetida é reescrita uma vez ou sai, nunca a mesma frase duas vezes, menos quando a pessoa pede para repetir, e nunca vira silêncio (conferido no código); se perguntarem se é robô, diz que é a assistente virtual | 10 "Montar" · "Agente IA" · "Preparar a resposta" · "Pedir outra resposta" · "Enviar resposta no Chatwoot" | paciente | todos | ✅ | DEC-282, DEC-307 |
| 4.03 | Áudio para texto | GPT-Transcribe (`gpt-transcribe`, DEC-434); só baixa anexo do endereço exato do Chatwoot da RXSync; os segundos de áudio vão à `ia_uso` (DEC-430) | 10 "Detectar áudio", "Medir o áudio", "Nomear o áudio", "Transcrever áudio", "Registrar o uso (áudio)" | paciente | todos | ✅ | — |
| 4.04 | Fotos e PDFs | Lê até 8 MB, nota interna e `documentos_recebidos`. O que ela não lê (Essencial, desligado, grande demais, ilegível, áudio sem fala ou que falhou, DEC-436), sem texto junto: um "Recebi, obrigada!" (um só para os arquivos em sequência, DEC-437; no começo de cada conversa, a IA se apresenta e agradece) e o "Precisa de você" em Hoje; ela nunca diz que não consegue abrir, ler, ver ou ouvir o arquivo (DEC-272, DEC-282) | 10 "Ler documento" · "Arquivo para a equipe" · "Preparar a resposta" | paciente | Gestão (o "Recebi": todos) | 🔘 (`func_documentos`) | DEC-272, DEC-282 |
| 4.05 | Juntar mensagens seguidas | Espera e responde ao conjunto | 10 "Aguardar", "Ainda vale?" | — | todos | ✅ | — |
| 4.05a | Só mensagem nova | Responde só mensagem nova do paciente, uma vez cada: nada do histórico que a reconexão reentrega, do próprio aparelho nem do menu de robô de empresa; assunto que não é da clínica fica sem resposta | 10 "Reservar mensagem" · "Mensagem é nova?" · `rx_mensagem_reservar` | — | todos | ✅ | DEC-272 |
| 4.05d | O remetente conferido | A assistente só responde à mensagem do WhatsApp com o remetente conferido; a outra fica em "Precisa de você" para a equipe | 10 "Mensagem é nova?" · "Mensagem confirmada?" · `rx_mensagem_sem_confirmacao` | — | todos | ✅ | DEC-557 |
| 4.05e | O limite do dia por conversa | Mais de 150 mensagens em 24 horas, áudio de mais de 8 MB ou 15 consultas futuras marcadas pela assistente: a equipe continua, e a pessoa é avisada | 10 "Conferir o limite do dia" · `rx_conversa_limite_equipe`, `rx_agenda_no_limite` | rotina | todos | ✅ | DEC-575 |
| 4.05c | A primeira mensagem antes do go-live | A mensagem do WhatsApp que chega antes de a clínica ir ao ar (o "oi" de teste depois de conectar) espera até 1 hora; quando a clínica vai ao ar, a assistente responde a ela, uma vez, só a última de cada conversa, com as regras de sempre (só mensagem nova, a clínica que respondeu cala a assistente) | 10 "Guardar na espera" · "Conferir o go-live" · `rx_espera_guardar`, `rx_espera_conferir` (`sql/166`) | paciente | todos | ✅ | DEC-319 |
| 4.05b | A regra que cala avisa | A mensagem nova de paciente que a assistente não responde por uma regra da clínica (o `ativo` NAO: pausada, suspensa, em implantação; atendendo só no teste; a caixa sem clínica; a conversa atribuída a alguém da equipe) vira um aviso em Alertas da Central, um por clínica e por motivo por dia, com o motivo e o caminho para voltar, sem dado do paciente; o teste de ponta a ponta do 10, sem celular, confere que a clínica ativa é respondida | 10 "Reservar mensagem", "Conversa atribuída?", "Avisar (conversa atribuída)" · `rx_calada_avisar` (`sql/163`) · `central_avisos` | RXSync | todos | ✅ | DEC-316 |
| 4.06 | Silêncio humano | A clínica respondeu (pelo celular ou pelo Chatwoot): a IA fica quieta naquela conversa por pelo menos 12 horas; no painel, 12 (padrão), 24 ou 48 horas (`pausa_humano_horas`) | 10 "Verificar silêncio humano" | — | todos | ✅ | DEC-113, DEC-272 |
| 4.06a | Urgência no silêncio | Com a assistente calada, a mensagem com sinal de urgência volta para ela (o texto de urgência da clínica e o aviso à equipe); com a clínica já na conversa, só a equipe é avisada | 10 "Conferir urgência" | — | todos | ✅ | DEC-587 |
| 4.07 | Números da equipe e de avisos | Não responde; o celular dos avisos recebe uma frase que explica por quê, até 1 a cada 7 dias (DEC-586); aviso `mensagem_equipe` (Enterprise); a lista lida com 200 números (cenários `10_numeros_sem_ia_200_*`, DEC-220) | 10 "Mensagem da equipe?" | equipe | todos | ✅ | DEC-034, DEC-220 |
| 4.08 | Franquia do mês | Soma o uso; avisa 80% e 100%; limita só com `limitar_franquia` | 10 "Dentro da franquia?" · `uso_mensagens` | rotina | todos | ✅ | DEC-065 |
| 4.09 | horarios_livres / ver_grade | Horários e grade com regras e feriados | 10 (postgresTool) | paciente | todos | 🔘 (`func_agendamento`) | DEC-122 |
| 4.10 | criar_agendamento | Confirmado na hora; regras no banco, também para dois pedidos no mesmo instante (DEC-567); briefing | 10 · `rx_agenda_regras` | paciente | todos | 🔘 | DEC-122 |
| 4.11 | remarcar_agendamento | A mesma consulta | 10 · `rx_agenda_remarcar` | paciente | todos | 🔘 | DEC-104, DEC-122 |
| 4.12 | cancelar_agendamento | Só a própria, só futura | 10 | paciente | todos | 🔘 | DEC-122 |
| 4.13 | confirmar_presenca | Pergunta qual quando há mais de uma | 10 | paciente | todos | ✅ | DEC-122 |
| 4.14 | Fila: entrar, aceitar, recusar, sair | — | 10 (postgresTool) | paciente | Gestão | 🔘 (`func_fila`) | DEC-123 |
| 4.15 | Pré-consulta | Perguntas antes de marcar | 10 `perguntas_preconsulta`, `perguntas_vaga` | paciente | Gestão | 🔘 | — |
| 4.16 | Reconhecer quem volta / 1ª vez ou retorno | — | 10 "Montar" | paciente | Gestão | 🔘 | DEC-023 |
| 4.17 | Não contatar (SAIR) | Para relacionamento e pesquisa; lembretes continuam | 10 `nao_contatar` | paciente | Gestão | ✅ | DEC-024, DEC-123 |
| 4.18 | Acionar equipe (urgência e pedido de pessoa) | WhatsApp para o número de avisos; se falhar, passa o telefone da recepção; desde o `sql/067`, também em Hoje › Precisa de você (30 dias); desde o `sql/074`, com a hora em que a assistente volta, e o chamado sai sozinho quando a equipe responde o paciente; desde o `sql/146`, o detalhe novo da mesma conversa (nas 12 horas do último aviso ou atualização) vai para o mesmo pedido (o motivo juntado), sem outro aviso nem outro item, a urgência sempre avisa, o pedido fica em Hoje 48 horas desde a última atualização e a frase à pessoa mostra o assunto; desde o `sql/283`, a mensagem que a IA não conseguiu responder também abre o "Precisa de você" e avisa pelo painel (sem o WhatsApp de avisos e sem calar a assistente) | 10 `acionar_equipe` → "Ferramenta da IA" (DEC-296) → Evolution · "Juntar ao chamado aberto" · `atendimento_chamados` | paciente | todos | ✅ | DEC-123, DEC-171, DEC-307, DEC-493 |
| 4.19 | Pesquisa de satisfação (nota) | 0–6 avisa a equipe; convite do Google para todos | 10 `registrar_avaliacao` → "Ferramenta da IA" (DEC-296) | paciente | Gestão | 🔘 (`pesquisa_ativa`) | DEC-025, DEC-026 |
| 4.20 | Retomada de conversa | Saiu: a assistente nunca começa nem retoma conversa sozinha; o caminho da retomada saiu do 10, o `followup_horas` não tem efeito e a `rx_retomada_reservar` saiu do banco (`sql/141`, DEC-289) | — | — | — | ❌ (saiu, DEC-282) | DEC-123, DEC-272, DEC-282, DEC-289 |
| 4.21 | Link de pagamento depois de marcar | Texto fixo, só do banco | 10 "Consultas para pagar" | paciente | todos | 🔘 (`func_pagamento_link`) | DEC-091 |
| 4.22 | Link do Asaas da clínica por consulta | O 10 chama o 32 | 10 → 32 (sub-workflow) | paciente | todos | 🔘 (Asaas conectado + valor) | DEC-092, DEC-120 (F-07) |
| 4.23 | Dono no WhatsApp | Só quando chama o assistente pelo nome (o da "Primeira mensagem", ou "assistente") no começo da mensagem, ou responde logo a uma pergunta dele, em até 10 minutos; o resto fica sem resposta e não conta. Vai ao assistente de gestão, conferido no Chatwoot; o 10 confere o `assistente_dono` e o 13 confere de novo pelo canal (o painel pede o `assistente_painel`) | 10 "É o dono?" → 13 | dono | Gestão | 🔘 | DEC-119, DEC-326 |
| 4.24 | Lembretes de consulta | Horários da clínica, 3 tentativas | 11 · `lembrete_tentativas` | paciente | todos | 🔘 (`func_lembretes`, entra SIM) | DEC-123 |
| 4.25 | Link no lembrete | Consulta não paga | 11 | paciente | todos | 🔘 (`pagamento_no_lembrete`) | DEC-091 |
| 4.26 | Oferta de vaga da fila | 1 hora por pessoa; modo médicos | 11 | paciente | Gestão | 🔘 (`func_fila`) | DEC-123 |
| 4.27 | Pesquisa de satisfação (envio) | `pesquisa_horas` depois, 1 a cada 30 dias; quem faltou não recebe (DEC-595) | 11 | paciente | Gestão | 🔘 | DEC-025 |
| 4.28 | Aviso de retorno vencido | Uma vez por consulta | 14 | paciente | Gestão | 🔘 (`func_retorno`) | DEC-022, DEC-027 |
| 4.29 | Convite para quem sumiu | Para depois de 2 sem resposta | 14 | paciente | Gestão | 🔘 (`func_reativacao`) | DEC-022 |
| 4.29a | Convite a quem faltou | No dia seguinte, a quem a equipe marcou como "Faltou" e não tem outra consulta; uma vez por falta; só em dia útil | 14 | paciente | Gestão | 🔘 (`func_falta`, entra desligada) | DEC-601 |
| 4.30 | Convite do Google para quem não respondeu | 2 dias depois, 1 por ano | 14 | paciente | Gestão | 🔘 | DEC-026 |
| 4.31 | Limites do relacionamento | Por dia, 10 nas 2 primeiras semanas, 5 por hora, 90 s entre envios, dia útil 9h–18h, sem feriado | 14 · `rx_reservar_envio` | rotina | Gestão | ✅ | DEC-022, DEC-028 |
| 4.32 | Reservio (sincronizar a cada 2 min) | Lê e grava consultas pela data de criação (a primeira leitura traz todas, página por página); liga a importada à reserva; lança o que ficou para trás; token recusado pausa | 12 | rotina | todos | 🔘 (`func_reservio`, só ativa) | DEC-100, DEC-116, DEC-134, DEC-173, DEC-311 · #82 |
| 4.32b | Reservio: a conferência reserva por reserva | A cada rodada, até 25 consultas (as das próximas 48 h de 10 em 10 min, até 60 dias de 6 em 6 h): cancelada no Reservio sai da agenda, apagada sai na segunda conferência (10 minutos depois da primeira), remarcada muda de horário, a reserva com um estado desconhecido vira a tarefa "conferir" sem parar as outras (DEC-313); o 11 só manda o lembrete de consulta conferida há menos de 15 minutos (a sem reserva, também a de antes de conectar, não recebe, DEC-313) e pede as outras ao 12 num ramo à parte (até 20 por rodada, uma rodada por vez). A conferência geral do `sql/158` manda os números à Central | 12; 11 → 12 | rotina | todos | 🔘 (`func_reservio`, só ativa) | DEC-311, DEC-313 |
| 4.32c | Reservio: a leitura pela data da consulta e a contagem do dia | De 10 em 10 min, a lista de horários de 60 dias à frente até hoje; o horário casa com a consulta pelo código da reserva; o que não casa procura primeiro, pelo código, a reserva que a RXSync já conhece (DEC-318) e, sem ela, tem a reserva buscada e trazida; roda também com a leitura pela criação falhando e pula a página com erro; a consulta cancelada na RXSync nunca volta, também a sem a reserva ligada e a que a equipe excluiu (`integracao_reservas_excluidas`; com a reserva ativa lá, abre a tarefa "Cancele no Reservio"; a reserva criada depois do cancelamento entra como consulta nova; a reserva guardada remarcada lá fica guardada com o horário novo, e o prazo do que fica guardado é do 03, DEC-320); a contagem "Reservio hoje / RXSync hoje" de cada clínica (com as confirmadas sem código à parte) fica gravada e vai à Central na primeira vez, quando fica diferente e quando volta a igual, com a hora dos horários sem reserva achada; uma rodada por clínica | 12 | rotina | todos | 🔘 (`func_reservio`, só ativa) | DEC-312, DEC-313, DEC-318, DEC-320 |
| 4.32a | A assistente marca pelo Reservio | Serviços marcados, horários livres do Reservio na hora, reserva criada antes de confirmar, remarcar com reserva nova; sem resposta do Reservio, ela diz que vai confirmar, e a equipe recebe a tarefa (DEC-568) | 10 → 12 ("Quando chamado (24 ou IA do 10)", DEC-296) | paciente | todos | 🔘 (`func_reservio` + serviço marcado) | DEC-173 |
| 4.33 | Pendências do Reservio (cancelar, cancelar a reserva antiga, lançar, bloquear, conferir) | A API do Reservio não cancela, não muda e não bloqueia: aviso uma vez com quem fez a mudança e lista no painel. "Conferir": o lembrete não saiu porque o Reservio não respondeu, a reserva não foi encontrada ou ainda não existe, ou o 12 falhou; sai sozinha quando a conferência der certo. A tarefa da consulta que a equipe excluiu leva o nome do paciente (DEC-320) | 12 → Evolution (WhatsApp de avisos) ou Central › Avisos | equipe | todos | ✅ | DEC-173, DEC-311, DEC-320 |
| 4.34 | Pagamento confirmado pelo Asaas da clínica | Relê o pagamento e marca a consulta paga | 32 `/asaas-clinica?c=` | rotina | todos | 🔘 | DEC-092, DEC-120 |
| 4.35 | Rotina dos links do Asaas da clínica | Desativa os que não servem; cria antes do lembrete | 32 (15 min) | rotina | todos | 🔘 | DEC-092 |
| 4.36 | Identificação como atendimento automático e link da política da clínica | Na primeira resposta e no lembrete de quem nunca conversou; os outros avisos dizem só "Aqui é da clínica" (DEC-602): "da Clínica ...", "da Dra. ...", "do Consultório ..." e "de" nos outros nomes (na primeira mensagem, "da") | 10 (prompt), 11, 13, 14 | paciente | todos | ✅ | Anexo I, item 1; DEC-500 |
| 4.37 | Follow-up de orçamentos sem resposta | Anexo I, item 3 | — | — | Gestão | ❌ (em implantação, declarado) | Anexo I, 3.1 |
| 4.38 | Integração por API com um sistema de gestão (fora o Reservio) | Anexo I, item 3 | — | — | Gestão | ❌ (em implantação, declarado) | Anexo I, 3.1 |

### 5. Assistente de gestão pelo WhatsApp do dono e no painel (workflow 13)

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 5.01 | Chat no painel | Com a sessão de quem conversa; papel aplicado no banco; pelo balão (3.61) | 13 `/assistente-dono` (cabeçalho `x-rxsync-painel`; recurso `assistente_painel`) | dono, equipe | todos | 🔘 (`assistente_dono_ativa`) | DEC-119, DEC-326 |
| 5.02 | Pelo WhatsApp da clínica | Até 3 números autorizados, DDD + 8, conferido no Chatwoot | 10 → 13 (código de uso único pedido ao banco, DEC-148) | dono | Gestão | 🔘 | DEC-034, DEC-119, DEC-148 |
| 5.03 | Perguntas (leitura) | `ver_agenda`, `ver_grade`, `ver_resultados`, `ver_assinatura`, `ver_paciente`; com o recurso, `ver_documentos` (`documentos`), `ver_lista_espera` (`fila`) e `ver_avaliacoes` (`pesquisa`): sem ele (o painel do Essencial), ficam de fora das instruções e do pedido à IA e o "Validar ação" recusa com a frase do plano | 13 → 24 | dono, equipe | todos (documentos, lista de espera e pesquisas: Gestão) | 🔘 | DEC-041, DEC-326 |
| 5.04 | Ações com confirmação | `criar_consulta`, `editar_consulta`, `cancelar_consulta`, `bloquear_horario`, `salvar_grade` (os ajustes do painel têm o fluxo próprio, 5.10). Desde o S11 (#203), no painel, a resposta que pergunta "Confirma?" vem com o cartão "Confirmar" e "Não" (que manda a resposta como mensagem), e depois o 13 diz o que mudou ("Dizer o que mudou", pelos passos do agente: só as ferramentas que mudam algo e deram certo). No WhatsApp, nada muda | 13 "Ferramenta do assistente" (por dentro) → 24, com o código de uso único ou a sessão | dono, equipe | Gestão | 🔘 (`dono_pode_editar`) | DEC-115, DEC-148 |
| 5.05 | Link de pagamento pelo assistente | Pergunta junto do "Confirma?" | 13 → 24 → 32 | dono, equipe | Gestão | 🔘 | DEC-099 |
| 5.06 | Recado a pacientes | Até 30 consultas com conversa, e até 10 recados em 24 horas (DEC-578); conta na franquia. Sem o `assistente_dono` (o painel do Essencial), fica de fora das instruções e do pedido à IA e o "Validar ação" recusa | 13 `avisar_pacientes` → Chatwoot | dono, equipe | Gestão | 🔘 | DEC-119, DEC-326 |
| 5.07 | Limite de perguntas | 20 por dia no Essencial e no teste, 60 nos outros (`rx_recursos.assistente_limite_dia`); o `dono_limite_dia` da clínica vale por cima. O "Desfazer" não conta | 13 · `uso_mensagens.dono` | — | todos | 🔘 | DEC-326 |
| 5.08 | Resumo do dia | Agenda do dia (ou de amanhã) no WhatsApp do dono; números da semana às segundas | 13 (15 min) → Evolution | dono | Gestão | 🔘 (`briefing_horario`) | #84 (fechada) |
| 5.09 | Formato e lugares | Responde no formato do WhatsApp (sem `**`, `#` nem asterisco solto). Os lugares das instruções são gerados da lista oficial, com o que fica em cada um, e cada caminho da resposta é conferido antes de enviar: o que não existe é trocado pelo certo ou por 'procure "…" na lupa do painel', com um aviso por dia em Alertas, sem a conversa | 13 "Dizer o que mudou", "Conferir caminhos da resposta" e o prompt (regra 12, `scripts/ia_listas.mjs`) | dono, equipe | Gestão | ✅ | #225, DEC-207 |
| 5.10 | Mudar os ajustes do painel pela conversa | Os campos do painel (65 dos 74), as perguntas frequentes, os feriados, os médicos e tipos e as perguntas antes de agendar. `ver_ajuste` lê; `propor_ajuste` guarda a proposta (antes e depois, 10 minutos); o assistente mostra "Vai mudar… Confirma?"; `confirmar_ajuste` só grava se a resposta veio depois da proposta. Ficam de fora o próprio assistente, o link de pagamento, a chave do Asaas, o telefone de urgência, o WhatsApp dos avisos, o e-mail da conta, o responsável técnico, a equipe, o plano, a cobrança, o WhatsApp da clínica e a exclusão da conta | 13 → banco (`assistente_propostas`, `sql/094`) → 24 (`salvar` e as ações da agenda, com as validações do painel; registro "pelo assistente de gestão") | dono, equipe (o que é só do dono, só o dono) | todos (o que pede recurso, só com ele) | 🔘 (`dono_pode_editar`) | DEC-209, DEC-326 |
| 5.11 | Desfazer um ajuste | **"Desfazer", no "O que mudou"** (painel; ao abrir a conversa, volta o que ainda dá para desfazer, também depois de recarregar e para outra pessoa da equipe), ou "Rúbia, desfaz" no WhatsApp (a última mudança de lá; com uma proposta esperando, é um "não" a ela): volta o que a confirmação mudou, uma vez, até 24 horas depois, sem nova pergunta; recusa se o ajuste mudou depois, se a proposta criou algo novo, se já foi desfeita ou se outro pedido está em andamento (2 minutos). A mudança é da clínica: qualquer pessoa do painel que pode mudar o ajuste desfaz, e fica quem pediu. A confirmação guarda o retrato de antes e o 13 avisa o de depois (`rx_assistente_ajuste_gravada`) | 13 → banco (`rx_assistente_ajuste_desfazer`, `rx_assistente_ajuste_desfaziveis`, `sql/173`) → 24 (o mesmo pedido de gravação, com o código de uso único) | dono, equipe (o que é só do dono, só o dono) | todos (WhatsApp: Gestão) | 🔘 (`dono_pode_editar`) | DEC-326 |

### 6. Central RXSync (o seu painel, `rxsync.com.br/central/`, workflows 04, 05 e 06)

**Entrada e segurança**

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 6.01 | Entrar: e-mail + senha + código no e-mail de cadastro | Código de 6 dígitos mandado só ao e-mail de cadastro da Central (nó "Mandar código por e-mail"); sem app autenticador | 04 `entrar`, `entrar_codigo` · `rx_central_preparar`, `rx_central_codigo_email`, `rx_central_codigo_conferir` (`sql/083`) | Jean | — | ✅ | DEC-186 |
| 6.02 | Criar senha / Esqueci a senha | O código de 6 dígitos no e-mail de cadastro da Central como fator único, com limites (desde o `sql/083`) | 04 `senha_pedir`, `senha_nova` | Jean | — | ✅ | DEC-186 · central.md ponto 8 |
| 6.03 | Lembrar este aparelho | Sem perguntar; gira a cada uso; 30/90 dias | 04 `retomar`, `lembranca_usada` · `central_lembrancas` | Jean | — | ✅ | DEC-109 · central.md 1 e 17 |
| 6.04 | Senha de novo no nível 3 | Depois de 12 horas | 04 `senha_reconfirmar` | Jean | — | ✅ | DEC-095 |
| 6.05 | Bloqueio por tentativas | 5 por IP, 20 no total | `rx_central_errou` | — | — | ✅ | DEC-058 |
| 6.06 | Aviso de toda entrada | Central › Avisos, assunto Entradas (DEC-184) | 04 | Jean | — | ✅ | DEC-059, DEC-184 |
| 6.07 | Aparelhos e sessões | Listar, encerrar, esquecer, sair de todos | `sessoes`, `encerrar_sessao`, `aparelho_esquecer`, `sair_todos` | Jean | — | ✅ | DEC-109 |
| 6.08 | Desbloqueio de emergência | Só SQL num PR (`rx_central_reiniciar`) | SQL | Jean | — | 🧩 (de propósito) | DEC-062 |

**Telas (leitura)**

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 6.09 | Hoje | "Precisa da sua atenção", 4 números do mês, mensagens e funil de 30 dias | `inicio`, `dinheiro` | Jean | — | ✅ (`tela_inicio`) | DEC-068 |
| 6.10 | Clientes (lista) | Filtros, busca, barra de uso | `clientes` | Jean | — | ✅ | DEC-068 |
| 6.11 | Ficha da clínica | Visão geral, Cobrança (foto do Asaas), Plano e recursos, Cadastro, Histórico | `cliente` | Jean | — | ✅ (`tela_cliente_completa`, `tela_cliente_asaas`) | DEC-063 a 065 |
| 6.12 | Dados protegidos | CPF, CNPJ, faturamento, IP e a cópia do aceite | `cliente_sensivel` | Jean | — | ⏸️ (`tela_cliente_sensivel` = NAO) | DEC-065 |
| 6.13 | Financeiro | Receita, pagantes, testes, atrasos, suspensos, cancelamentos | `dinheiro` | Jean | — | ✅ | #82 (regras repetidas) |
| 6.14 | Saúde do sistema | Falhas, WhatsApp, integrações, avisos de eventos, SQL | `sistema` | Jean | — | ✅ | DEC-060 |
| 6.15 | Análise › Crescimento | 30 e 90 dias, origens, conversão, tempo até o go-live e a medição dos leads (o total, os respondidos em 24 horas, a mediana até a resposta, os que viraram cliente e por origem) e, desde o `sql/155`, a medição do cadastro progressivo por semana, com as metas (DEC-304); as listas de pedidos e de mini testes passaram a Leads (6.15a, DEC-264) | `funil`, `funil_completo` | Jean | — | ✅ | DEC-224, DEC-264, DEC-304 |
| 6.15a | Operação › Leads | O funil do lead ao teste e à contratação, uma pessoa por etapa (o pedido de demonstração, o teste ao vivo, o cadastro parado, o pedido do chat da Maria e a clínica que aceitou os Termos), em Sem resposta, Em conversa, Em teste, Contratou e Encerrados, sem as clínicas que não contam nos totais (DEC-407); o lead com a linha do tempo (o que a Maria recebeu e as marcas); "Já respondi" num toque, com "Desfazer", e "Encerrar o lead" com o motivo; no Hoje, os sem resposta (atenção depois de 24 horas); a lista de 100 em 100, com o "Ver mais", e o `#leads/c-CLI-…` abrindo a ficha (DEC-422) | `leads`, `lead`, `lead_marcar`, `lead_encerrar`; `sql/224`, `sql/232` | Jean | `tela_leads` | ✅ | DEC-264, DEC-267, DEC-407, DEC-422 |
| 6.15b | Operação › Leads como CRM | As telas de Leads são as do quadro (6.15c); estas três visões ficam só de reserva, para um servidor sem ele: Para fazer, Funil (5 etapas, com quantas clínicas e quanto valem) e Perdidos com o motivo; a próxima ação com quem faz e a data, a temperatura, a busca e os filtros; a pessoa e a aba Acompanhamento da ficha, com o que a Maria fez; mudar a etapa, o plano provável, a nota, perder e reabrir; no Financeiro, o que entra hoje, se todos os leads fecharem e o mais provável, com a conta aberta | `crm_leads`, `crm_lead`, `receita`, `crm_acao`, `crm_dono`, `crm_mover`, `crm_plano`, `crm_nota`, `crm_reabrir`, `crm_perdido` | Jean | `tela_leads_crm` (ligada) | ✅ | DEC-485 |
| 6.15c | Operação › Leads e Clientes em quadro | Cada clínica numa coluna que anda pelos fatos; quem apaga a conta ou deixa o teste acabar sem pagar fica em Leads, em "Saiu do teste", com o dia e até onde chegou, e o Jean é avisado na hora; mover o cartão de Leads (mouse, dedo ou "Mover"), com "Desfazer"; a ficha ao lado; "Precisa de você" com o motivo e o "Resolvi"; quem está esfriando; os perdidos e quem saiu; a busca e a Lista; a tela aberta se atualiza sozinha, sem renovar a sessão | `crm_quadro`, `crm_marca`, `crm_mover`, `crm_resolvi`; `sql/285`, `sql/287`; `rxsync-website` `central/fonte/09_quadro.js` | Jean | `tela_leads_crm` (ligada) | ✅ | DEC-496, DEC-504 |
| 6.16 | Análise › Uso e limites | Mensagens × franquia, projeção | `uso` | Jean | — | ✅ | — |
| 6.17 | Avisos (grupo Operação, DEC-191) | A central de avisos: o texto, os não lidos, a busca, marcar como lidos (todos, ou um só pelo "Lido", DEC-426) e apagar; agrupados por dia, 50 de cada vez, cada tipo com nome (auditoria de 01/11/2026); o "Mandar alerta de teste" fica em Mais › Segurança (DEC-187) | `avisos_ver`, `avisos_lidos`, `aviso_apagar`, `avisos_apagar_lidos`, `aviso_teste` (`rx_central_extra`); `aviso_lido` (`rx_central_aviso_lido`) | Jean | — | ✅ | DEC-179, DEC-426 |
| 6.18 | Análise › Agregados de pacientes | Contagens e médias por clínica | `agregados` | Jean | — | ⏸️ (só por SQL, depois do jurídico) | DEC-057 |
| 6.19 | Segurança › Registro (grupo Sistema, DEC-191) | 300 últimos eventos | `registro` | Jean | — | ✅ | — |
| 6.20 | API (Enterprise) (grupo Sistema, DEC-191) | Chaves, uso de 7 dias | `chaves_api` | Jean | — | ✅ | — |
| 6.21 | Ajustes da Central | Liga/desliga num toque, sinal de vida, aparência (Clara, o padrão, ou Escura, desde a entrega 5 do novo front, DEC-156) | `config`, `ligar_chave` | Jean | — | ✅ | DEC-066, DEC-087 |

**Edições da clínica** (nível entre parênteses, DEC-066)

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 6.22 | Editar assistente, configurações e botões (1) | As mesmas regras do painel | `cliente_editar_assistente`, `_configuracoes`, `_recursos` | Jean | — | ✅ | DEC-065 · #82 (validação em dois lugares) |
| 6.23 | Editar dados da empresa (2) | Garante a cópia fixa do aceite antes | `cliente_editar_empresa` | Jean | — | ✅ (`editar_empresa`, ligada desde 03/11/2026) | DEC-065 |
| 6.24 | Limites (1; limitar = 2) | Franquia, limite do assistente, relacionamento, info extra, envios | `editar_limites`, `franquia_aviso_registrar` | Jean | — | ✅ | DEC-065 |
| 6.25 | Liberar e revogar recurso do Gestão (2) | Com motivo e data de fim; desde a DEC-392, também na clínica em teste grátis, qualquer que seja o plano escolhido (vale sozinha quando ela fica num plano sem o recurso) | `recurso_liberar`, `recurso_revogar` · `sql/209` | Jean | — | ✅ | DEC-063, DEC-392 |
| 6.26 | Trocar plano (3) | Oficial ou proposta do Enterprise, pela fila do Asaas | `plano_trocar` | Jean | — | ✅ (`editar_plano`, ligada desde 03/11/2026) | DEC-064 |
| 6.27 | Preço especial (3) | Com motivo e combinado | `preco_especial` | Jean | — | ✅ (`editar_preco`, ligada desde 03/11/2026) | DEC-064 |
| 6.28 | Cobrança: próxima data, vencimento, "Cancelar a cobrança da implantação" (era "Isentar a implantação", DEC-182), recebido em dinheiro (3) | Pela fila do Asaas | `cobranca_*`, `implantacao_isentar`, `pagamento_receber_dinheiro` | Jean | — | 🟡 (`editar_cobranca`, ligada desde 03/11/2026; o aviso de pagamento se prova no primeiro pagamento de verdade) | DEC-064 |
| 6.28a | Cobrança: "Pix combinado fora do Asaas" (3), marcar e desmarcar, com motivo e, para marcar, como foi combinado; só clínica contratada | Grava `cadastro.pagamento_fora_asaas` (2.07a), uma linha em combinados e o registro | `cobranca_pix_combinado` (`rx_central_pix_combinado`, `sql/111`) | Jean | — | ✅ (`editar_cobranca`, ligada desde 03/11/2026) | DEC-223 · DEC-226 |
| 6.29 | Foto do Asaas (1) | Pede uma foto nova | `asaas_foto_atualizar` | Jean | — | ✅ | DEC-064 |
| 6.30 | Estender o teste (3) | Até 30 dias a mais, ou os 7 dias contados da volta da clínica, calculada pela agenda (`sql/253`) | `teste_estender` | Jean | — | ✅ (`editar_teste`, ligada desde 03/11/2026) | DEC-064, DEC-451 |
| 6.31 | Suspender (3), reativar (2), pausar e retomar (2) | Suspensão com motivo; pausa a pedido (8.4), que grava a `pausa_pedido_em`; só a Central retoma (desde a DEC-334, o painel não retoma) | `situacao_*` | Jean | — | ✅ (`editar_situacao`, ligada desde 03/11/2026) | DEC-065, DEC-317, DEC-334 |
| 6.32 | Agendar (3) e desfazer (2) cancelamento | Com e-mail à clínica | `cancelamento_*` | Jean | — | ✅ (`editar_situacao`, ligada desde 03/11/2026) | DEC-064 |
| 6.33 | Links: como entrar (2), encerrar acessos (3); o link da conexão saiu do menu com a DEC-301 (o `link_conectar_reenviar` fica só no servidor) | E-mail ao e-mail do cadastro | `link_painel_reenviar`, `link_painel_novo`, `link_conectar_reenviar` | Jean | — | ✅ (`editar_links`) | DEC-094, DEC-097 |
| 6.33a | Bloquear a entrada (2): quem está no painel sai e ninguém da clínica entra; liberar (2) | Grava `cadastro.entrada_bloqueada_em`, fecha as sessões, os aparelhos lembrados e os códigos; nada é apagado e nenhum e-mail vai à clínica | `cliente_bloquear`, `cliente_desbloquear` (`rx_central_entrada`, `sql/333`) | Jean | — | ✅ | DEC-570 |
| 6.34 | Reenviar onboarding (2) | Volta a clínica ao estado do 20 ou 30 | `reenviar_onboarding` | Jean | — | ✅ (`editar_onboarding`) | DEC-053 |
| 6.35 | Clínica de teste da cobrança (3; limpar 2) | Para o teste no sandbox (só aparece no sandbox; desde o `sql/205`, a CLI-914, para o 30 não a cobrar) | `cobranca_teste_definir` | Jean | — | ✅ | DEC-064 |
| 6.69 | Excluir a clínica (3) | **Clientes › (a clínica) › Ações › "Excluir a clínica".** De teste: apaga tudo na hora (o WhatsApp e o Chatwoot também, pelo 31 chamado na hora). De verdade, a pedido dela (abre mão dos 15 dias): apaga na hora e guarda só o cadastro, o aceite e o pedido (5 anos). De verdade, sem o pedido: encerra hoje, desconecta o WhatsApp na hora e os dados saem em 15 dias. Nos três casos, ela sai de "Todas" na hora. O lead sem aceite repetido de uma conta da mesma clínica (o mesmo telefone ou o mesmo e-mail; o nome não casa sozinho e o telefone genérico não casa): os dados pessoais saem na hora, sem e-mail à clínica, e a Central diz qual conta continua igual; com algo na Evolution, no Asaas ou no Chatwoot, ele segue pelo 31 e a Central avisa do e-mail de encerramento | `cliente_excluir` · `rx_central_clinicas`, `rx_clinica_apagar_ja`, `rx_cadastro_conta_igual`, `rx_cadastro_tel_chave`, 31 | Jean | — | ✅ | DEC-190, DEC-205, DEC-396 |
| 6.70 | Excluir várias clínicas de teste (3) | Só no filtro das de teste; "EXCLUIR" e o número | `cliente_excluir_lote` | Jean | — | ✅ (servidor; a tela no PR 4) | DEC-190 |
| 6.71 | Marcar como clínica de teste (3) | Só quem nunca pagou; sai dos números | `cliente_marcar_teste` | Jean | — | ✅ (servidor; a tela no PR 4) | DEC-190 |
| 6.72 | Editar o cadastro (2; 3 com o e-mail de entrada) | **Clientes › (a clínica) › Ações › "Editar o cadastro"**: uma folha com o contato, a empresa, o e-mail de entrada do dono (aviso ao antigo e ao novo) e, na de teste, a modalidade | `cliente_editar_cadastro` | Jean | — | ✅ | DEC-190, DEC-206 |
| 6.36 | Chaves da API: criar (2), revogar (3), limites (1) | A chave aparece uma vez | `chave_api_*` | Jean | Enterprise | ✅ (`editar_chaves_api`, ligada desde 15/10/2026) | DEC-031 |
| 6.37 | Destino dos avisos de eventos: definir e desligar (2) | O segredo aparece uma vez | `aviso_destino_*` | Jean | Enterprise | ✅ (`editar_avisos_eventos`, ligada desde 15/10/2026) | DEC-032 |
| 6.38 | Desfazer (2) | Limites, chave criada, edições e liberações (não desfaz o Asaas) | `desfazer` | Jean | — | ✅ | DEC-066 · central.md ponto 13 |

**~~Prospecção~~** (saiu em 01/12/2026, DEC-224)

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 6.39 | ~~(prospecção)~~ | Saiu (DEC-224) | — | — | — | — | DEC-224 |
| 6.40 | ~~(prospecção)~~ | Saiu (DEC-224) | — | — | — | — | DEC-224 |
| 6.41 | ~~(prospecção)~~ | Saiu (DEC-224) | — | — | — | — | DEC-224 |
| 6.42 | ~~(prospecção)~~ | Saiu (DEC-224) | — | — | — | — | DEC-224 |
| 6.43 | ~~(prospecção)~~ | Saiu (DEC-224) | — | — | — | — | DEC-224 |
| 6.44 | ~~(prospecção)~~ | Saiu (DEC-224) | — | — | — | — | DEC-224 |
| 6.45 | ~~(prospecção)~~ | Saiu (DEC-224) | — | — | — | — | DEC-224 |
| 6.46 | ~~(prospecção)~~ | Saiu (DEC-224) | — | — | — | — | DEC-224 |
| 6.47 | ~~(prospecção)~~ | Saiu (DEC-224) | — | — | — | — | DEC-224 |
| 6.48 | ~~(prospecção)~~ | Saiu (DEC-224) | — | — | — | — | DEC-224 |

**~~Demonstrações~~** (saiu no `sql/102`, DEC-214)

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 6.49 | ~~Lista e link~~ | Saiu (DEC-214) | — | — | — | — | DEC-214 |
| 6.50 | ~~Criar, editar, desativar, reativar, ver e apagar links~~ | Saiu (DEC-214) | — | — | — | — | DEC-214 |

**Coleta e avisos que alimentam a Central**

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 6.52 | WhatsApp das clínicas | `connectionState` a cada 10 min; o motivo `whatsapp` quando a vigia do 23 marcou o aparelho desfeito pelo WhatsApp (DEC-257) | 05 · `central_whatsapp` (`sql/120`) | rotina | — | ✅ | DEC-060, DEC-257 |
| 6.54 | Avisos com o texto | Categoria, tipo, clínica e o texto de cada aviso (90 dias); números longos só com os 4 últimos dígitos | 02 → `central_avisos` | rotina | — | ✅ | DEC-179 |
| 6.66 | Notificações no aparelho | Sinal vazio (VAPID em JavaScript puro); o aparelho pergunta só os números; Central por assunto (Mais › Segurança), painel só "Precisa de você" (cartão em Hoje no app instalado) | 02 "Mandar notificações"; `rx_push_*`, `rx_painel_push` | Jean, dono, equipe | — | ✅ | DEC-181 |
| 6.67 | O aviso que chama o Jean | Só quando alguém fica parado sem ele: pela Maria, no WhatsApp, com a chave `aviso_negocio` (ligada desde 30/12/2026, `sql/302`). O WhatsApp que caiu e o pedido de saída, e tudo com ela desligada, vão pelo aparelho e, em Alertas e Falhas, pelo e-mail "Alerta na Central", sem o texto. O resto fica guardado, já lido. "Mandar alerta de teste" em Mais › Segurança (bloco Notificações neste aparelho) testa o aparelho e o e-mail de emergência | 02 · `rx_aviso_tipos` · 44 | Jean | — | ✅ | DEC-179, DEC-520, DEC-525 |
| 6.67a | E-mail de emergência | Um e-mail só, para a caixa dos alertas, com o que a Maria não pôde avisar, a cópia do banco atrasada e o contato novo que não chegou a ela em 10 minutos | 01 (2 min) · `rx_emergencia_lote` | rotina | — | ✅ | DEC-520 |
| 6.55 | Falhas sem a mensagem | Workflow, nó, execução e o motivo, de uma lista fechada (`sql/319`, DEC-552); desde o `sql/189`, cada falha (workflow e tipo) avisa uma vez, de novo a cada 6 horas se continua e "Voltou a funcionar" só depois de 3 rodadas com sucesso seguidas do mesmo workflow, pelo caminho da falha (o nó dela), sem erro nem de um nó que "continua se falhar" (nós "Conferir erros da rodada" e "Registrar rodada com sucesso", `sql/192`, DEC-349); em Avisos, no assunto Falhas, o estado em palavra ("Aberta", "Voltou a funcionar" ou "Fechada", a que o `sql/189` fechou por silêncio), as vezes e o "Já vi" | 01 → `central_falhas`, `central_falhas_estado` | rotina | — | ✅ | DEC-056, DEC-346, DEC-349 |
| 6.56 | Pedidos ao Asaas | Fila executada pelo 31 a cada 15 min | `central_pedidos_asaas` | rotina | — | 🟡 (produção desde a DEC-388; o aviso de pagamento se prova no primeiro pagamento de verdade) | DEC-064 |
| 6.57 | E-mail à clínica | Só para o e-mail do cadastro | 04 "Mandar e-mail à clínica" (Resend) | — | — | ✅ | DEC-065 |

**IA da Central e Análise › Métricas (PR 3: o servidor; PR 4, `rxsync` #77: a tela)**

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 6.61 | IA da Central: perguntar | Responde só com o que as telas devolvem (`ler`), sem o "nunca" (CPF, CNPJ, senhas, chaves, IP, texto das conversas; e-mail e telefone mascarados); 100 por dia, 10 por minuto; a pergunta fica 12 meses no registro, sem a resposta, com o consumo (desde o `sql/156`, também o do cache de prompt da OpenAI, DEC-309) | 04 `assistente_perguntar` → 06 (o Claude, pelo 08) · `rx_central_ia`, `central_ia_pedidos` | Jean | — | ✅ (`tela_assistente`, ligada desde 23/10/2026; assistente ao lado e "Perguntar ao assistente" na ficha, `rxsync` #77) | DEC-144, DEC-145, DEC-309 |
| 6.62 | IA da Central: propostas | A IA só propõe (`propor`); o banco calcula o antes e o depois (limpos) e a mudança roda pelo "Confirmar" (nível 3: o nome), com `via: assistente` no registro; 5 por pergunta, 30 por dia, vencem em 30 minutos | 04 `proposta_ver`, `proposta_confirmar`, `proposta_descartar` · `central_ia_propostas` | Jean | — | ✅ (com o assistente; cartões com Confirmar e Descartar, `rxsync` #77) | DEC-145 |
| 6.63 | Análise › Métricas | MRR (anual à vista ÷ 12), pagantes, ticket médio, cancelamentos, conversão de teste, dias até o go-live, "Custo de IA do mês" (desde a DEC-429: toda a IA do 08, o atendimento das clínicas, o assistente de gestão e o da Central, cada provedor pelo seu preço; desde a DEC-430, também o áudio e o documento do 10, o mini teste do 40 e a volta da reserva do 09, o áudio pelo preço por minuto; o dólar e os preços por modelo na `central_config`, mudados pela ação `custo_ia_preco_salvar`, nível 1, fora do assistente; o aviso `ia_custo_mes` acima de R$ 300, uma vez por mês, sem cortar nada; o total de mensagens do atendimento ao lado) e o uso da IA da Central | 04 `metricas`, `custo_ia_preco_salvar` · `rx_central_metricas` | Jean | — | ✅ (`tela_metricas`, ligada desde 23/10/2026; Análise › Métricas, `rxsync` #77) | DEC-146, DEC-224, DEC-429, DEC-430 · #82 |
| 6.64 | Ficha: pausa do painel e envios das conversas | Quando e o papel de quem pausou pelo painel (sem o e-mail); os 5 últimos envios das conversas | 04 `cliente` · `rx_central_tela_cliente` | Jean | — | ✅ (Visão geral e Histórico da ficha, `rxsync` #77) | DEC-147 (N-23) |
| 6.64a | A clínica que está parando de usar | **Hoje, e a ficha da clínica, em Visão geral.** A última entrada no painel, as consultas marcadas em 14 dias contra os 14 de antes e o WhatsApp; só na clínica cliente, no ar há 14 dias. Sem nota e sem mensagem à clínica | 04 `inicio` e `cliente` (`sql/364`) | Jean | — | ✅ | DEC-604 |
| 6.65 | Visual claro da Central | Os tokens do Âncora (`assets/ancora/tokens.css`), menu lateral, trilho e barra claros, Inter até 600, "Clara ou Escura", o ícone do logo no alto, os nomes do painel (Acessos recentes, Agrupar pacientes, Perguntas antes de agendar) e singular e plural certos; `theme-color` e manifest brancos | `central/fonte/` | Jean | — | ✅ | DEC-068, DEC-156 |
| 6.73 | A árvore da Central | **Menu lateral:** Operação, Análise e Sistema. **iPad em pé:** Hoje, Clientes, Avisos, Financeiro e Mais. **Celular:** Hoje, Clientes, Avisos e Mais. Mais em 3 grupos (o grupo Vendas e a Prospecção saíram, DEC-224) | `central/fonte/03_casca.js` (`SECOES`, `TRILHO`, `BARRA`) | Jean | — | ✅ | DEC-191, DEC-224 |
| 6.74 | Congelar, renovar e reativar a clínica (3; renovar 2) | **Clientes › (a clínica) › Ações, "Congelar"**: sem cobrança (a assinatura sai do Asaas), painel fechado, assistente e rotinas paradas, WhatsApp desconectado; os dados ficam. 90 dias, renovável, com aviso em Clientes. "Reativar" recria a assinatura com o vencimento escolhido (o antigo mais os dias congelados; até 90 dias, ou até o sugerido no anual à vista) | `cliente_congelar`, `cliente_congelar_renovar`, `cliente_descongelar` · 31 | Jean | — | ✅ | DEC-206, DEC-215 |
| 6.75 | A lista de clínicas sem as que saíram | "Todas" sem as canceladas e excluídas (filtro próprio); pausadas e congeladas com selo; filtro "Congeladas" | `clientes` (`saiu`) | Jean | — | ✅ | DEC-206 |
| 6.68 | Instalar a Central | **Hoje, no fim, só no navegador:** "Instale a Central", com o passo a passo e "Agora não" por 30 dias neste aparelho (auditoria de 01/11/2026); o mesmo passo a passo em Mais › Segurança (bloco Notificações neste aparelho) | `central/fonte/11_app.js`, `central/sw.js` | Jean | — | ✅ | DEC-181 |

**O que a Central não faz, de propósito (DEC-053)** — conversas e dados de pacientes, conteúdo das execuções, credenciais
e segredos, SQL livre, apagar clínica, ligar ou desligar workflow, modo suporte.

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 6.58 | Ver o `painel_registro` das clínicas | Quem entrou no painel e o que fez, com o IP (fora da IA da Central) | `cliente_painel_historico` | Jean | — | ✅ (`tela_cliente_completa`; `rxsync` #76) | DEC-136, DEC-145 |
| 6.59 | Ver o uso da API e os avisos de eventos de uma clínica | Além da contagem de 7 dias | — | Jean | — | 🟡 (só contagem) | — |
| 6.60 | Estado do backup | — | — | Jean | — | — (sem tela: o backup do banco é manual, feito pelo Jean, DEC-158; nada a mostrar) | #100 (fechada), DEC-158 |


### 7. Backend (n8n, banco e publicação)

**Workflows por área** (32 no n8n, todos da RXSync, com o 06; o 43 saiu na DEC-214 e o 42 na DEC-221; ligados, conferido no arquivo `active`)

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 7.01 | 00 Aplicar SQL | Roda cada `sql/` novo, com o token e a prova OIDC do GitHub | `/aplicar-sql` · `rx_aplicar_sql` | Action | — | ✅ | DEC-106, DEC-108 · #94, #144 |
| 7.02 | 01 Alerta de erro | Falha em qualquer workflow → Central (`central_falhas`, `central_falhas_estado`) e, pelo 02, Avisos, já lida, para o Claude, sem e-mail (DEC-520; a do 10 e a do 23, que podem deixar cliente sem resposta, chamam o Jean); só na falha nova, a cada 6 horas se continua e quando volta a funcionar (DEC-346; só com 3 rodadas com sucesso seguidas, DEC-349): workflow, nó, o tipo do erro e o motivo, de uma lista fechada (DEC-552); a mensagem só no "Parar com erro", mascarada (PR B da #191) | gatilho de erro | rotina | — | ✅ | DEC-056 · #179 |
| 7.03 | 02 Avisos (o nome mudou em 01/11/2026, DEC-187) | Grava o aviso com o texto em Central › Avisos (90 dias), manda as notificações e o e-mail pela rota do tipo (DEC-520); desde o PR 8 da #225, todo aviso interno fica aqui (o nome mudou em 01/11/2026, sem mudar o id); os workflows chamam o 02 por dentro do n8n, sem webhook e sem senha (DEC-296) | gatilho "Aviso de outro workflow" (o `/notificar` saiu), `/notificar-github` | workflows, Action | — | ✅ | DEC-055, DEC-128, DEC-296 · #94, #179 |
| 7.04 | 03 Limpeza | Prazos de guarda todo dia às 3h13 (com o mini teste, desde o `sql/062`, e os dados pessoais do cadastro 5 anos depois do fim, desde o `sql/065`, DEC-168) | relógio · `rx_limpeza_prazos`, `rx_central_limpar`, `rx_painel_limpar` | rotina | — | ✅ (etapa que falha avisa em Alertas) | DEC-051, DEC-134 |
| 7.05 | 04, 05 e 06 Central | Seção 6 | — | — | — | ✅ | — |
| 7.06 | 10 a 14 Atendimento | Seção 4 e 5 | — | — | — | ✅ | — |
| 7.07 | 20 a 29 Clientes | Seções 2, 3 e 8 | — | — | — | ✅ | — |
| 7.08 | 30 a 32 Financeiro | Seções 2 e 4 | — | — | — | 🟡 (produção desde a DEC-388; o aviso de pagamento se prova no primeiro pagamento de verdade) | DEC-388 |
| 7.09 | 40 a 42 Site | Seção 1 | — | — | — | ✅ | — |
| 7.10 | ~~50 (prospecção)~~ | Saiu (DEC-224); o arquivo saiu da pasta `n8n/` e a publicação o arquiva no n8n | — | — | — | — | DEC-224 |
| 7.11 | ~~51 (prospecção)~~ | Saiu (DEC-224); o arquivo saiu da pasta `n8n/` e a publicação o arquiva no n8n | — | — | — | — | DEC-224 |
| 7.12 | ~~52 (prospecção)~~ | Saiu (DEC-224); o arquivo saiu da pasta `n8n/` e a publicação o arquiva no n8n | — | — | — | — | DEC-224 |
| 7.13 | ~~53 (prospecção)~~ | Saiu (DEC-224); o arquivo saiu da pasta `n8n/` e a publicação o arquiva no n8n | — | — | — | — | DEC-224 |
| 7.14 | ~~54 (prospecção)~~ | Saiu (DEC-224); o arquivo saiu da pasta `n8n/` e a publicação o arquiva no n8n | — | — | — | — | DEC-224 |

**Rotinas agendadas** (19 relógios, contados em 01/12/2026; tabela de horários em "Comunicações")

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 7.15 | Relógios de minuto a minuto (ou menos) | 27 (avisos), 28 (envios) | — | rotina | Enterprise (27, 28) | ✅ | DEC-032, DEC-033 |
| 7.16 | Relógios de 2 a 15 min | 11, 12, 13, 14, 21, 23 (×2), 30, 31, 32, 05 | — | rotina | — | ✅ | clientes.md ponto 4 (23 e 25 sem intervalo escrito) |
| 7.17 | Diárias | 03 (3h13), 31 (8h10), 25 (de hora em hora, ações às 8h) | — | rotina | — | ✅ | — |

**Funções principais do banco** (405 com o `sql/062`; lista completa no `banco.md`)

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 7.18 | Plano e recursos | `rx_plano`, `rx_recursos`, `rx_plano_enterprise`, gatilho `rx_cadastro_plano_desce` | `sql/029`, `sql/046` | todos | — | ✅ | DEC-063, DEC-102 |
| 7.19 | Preços | `rx_precos`, `rx_preco_oficial`, `rx_taxa_implantacao` | tabela `precos` | 20, 24, 04 | — | ✅ | DEC-048 |
| 7.20 | Gravar cadastro | `rx_tabela_atualizar`, `rx_tabela_inserir`, `rx_painel_cadastro_gravar` | — | — | — | ✅ | — |
| 7.21 | Agenda | `rx_na_grade`, `rx_ocupado`, `rx_agenda_regras`, `rx_agenda_remarcar`, `feriado_nome` | — | 10, 24 | — | ✅ | DEC-122 · #82 (feriado em dois lugares) |
| 7.22 | Pacientes | `rx_paciente_painel` e família, `rx_tel_chave`, `rx_marcar_conversou` | — | 10, 12, 24 | — | ✅ | DEC-017, DEC-035 |
| 7.23 | Painel | `rx_painel`, `rx_painel_token`, `rx_painel_pode`, `rx_painel_acao_nivel` | `sql/042`, `sql/051` | 12, 13, 23, 24, 29, 32 | — | ✅ | DEC-097, DEC-115 |
| 7.24 | Central | `rx_central`, `rx_central_niveis`, `rx_central_leituras`, `rx_central_tela_*`, `rx_central_cliente`, `rx_central_editar` | `sql/027` a `sql/056` | 04 | — | ✅ | DEC-066, DEC-085 |
| 7.25 | ~~Funções da prospecção~~ | Saíram no `sql/112` (DEC-224), com as tabelas `prosp_*`, os gatilhos e as colunas de origem do cadastro | — | — | — | — | DEC-224 |
| 7.26 | Pagamentos da clínica | `rx_pagamento_*` | `sql/037`, `038`, `044`, `053` | 10, 11, 24, 32 | — | ✅ | DEC-091, DEC-092 |
| 7.27 | Fim da clínica | `rx_clinica_apagar`, `rx_cadastro_campos_contrato`; 5 anos depois, `rx_cadastro_cinco_anos` (`sql/065`); a caixa do WhatsApp de quem nunca foi ao ar sai também, achada pelo webhook da instância (nunca a de outra clínica) | — | 25, 31, 03 | — | ✅ | DEC-038, DEC-121, DEC-168, DEC-412, DEC-414 · #190 |
| 7.28 | Segredos e assinaturas | `config_segredos`, `rx_chatwoot_assinatura`, `rx_hmac_sha256`, cifra com `chave_integracao` | — | 00, 02, 10, 12, 27, 32 | — | 🟡 (a chave da cifra mora no mesmo banco; fica assim, DEC-161) | DEC-046, DEC-119, DEC-161 |

**Limpezas e publicação**

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 7.29 | Prazos de guarda | Tabela do `banco.md` seção 10 | 03, 40, 24, 29 | rotina | — | ✅ | DEC-051 · #158 |
| 7.30 | Action "Publicar no banco e no n8n" | SQL em ordem e workflows alterados | `.github/workflows/publicar.yml` | Merge | — | ✅ (compara com o último commit publicado; só os SQL que faltam; tenta de novo na falha de rede, até 8 minutos, com 30 s para conectar; sem conexão, passa a outra máquina) | DEC-080, DEC-141, DEC-387, DEC-416, DEC-456 |
| 7.31 | Action "Cópia diária" | n8n → ramo `copia-n8n` às 6h ou com `backup-agora`; tenta de novo na falha de conexão e, sem conexão, passa a outra máquina | `backup.yml` | rotina | — | ✅ | DEC-005, DEC-420, DEC-456, DEC-571 |
| 7.32 | Action "Conferir pull request" | `verificar.mjs` e, desde o PR B da #191, os cenários e os testes num Postgres só do teste (`rodar_testes.mjs`) | `conferir.yml` | PR | — | ✅ | — |
| 7.33 | Action "Sincronizar etiquetas" | `.github/etiquetas.json` | `etiquetas.yml` | Merge | — | ✅ | DEC-007 |
| 7.34 | Backup do banco | O `rxsync` e o banco do n8n a cada 2 dias, com 8 dias de guarda e a volta provada ([como](../copia-do-banco.md)); o servidor inteiro, uma vez por semana, pela Hostinger | `instalacao/copia.sh`, `instalacao/copia.compose.yml`, `sql/289`, `sql/292` | rotina | — | ✅ | DEC-511, DEC-512, DEC-494 |
| 7.35 | Conhecimento da Maria | `maria/conhecimento.md` e `maria/perguntas.json` conferidos em todo PR; a Action "Publicar na Maria" manda o arquivo e os preços ao n8n dela no Merge; "Os modelos de mensagem" traz a cobrança e os 9 textos aprovados do lead quente e do teste (DEC-442); "Os fatos", os 18 que ela usa (DEC-527) | `scripts/maria_conhecimento.mjs`, `maria.yml` | Merge | — | ✅ | DEC-258, DEC-442, DEC-527, DEC-529 |
| 7.36 | Caixa do WhatsApp e origem do lead | A caixa desmarcada "Aceito que a RXSync fale comigo pelo WhatsApp, inclusive pelo atendimento automático dela." no cadastro, no teste ao vivo e no pedido de demonstração, com a hora e o texto; a campanha (UTM) no cadastro; o domínio do site de onde a pessoa veio (só o domínio, na aba) no teste, no pedido de demonstração e no chat, e, na Central › Leads, a origem em palavras: a fonte primeiro (ChatGPT, Google, Instagram, "outro site: dominio"...), o meio, a campanha e a página, para todos os tipos de lead, e o "Leads por fonte" no Crescimento (DEC-417); o cadastro parado há 12 meses com os dados apagados | 20, 40, 41, 45, 03, 04; `sql/121`, `sql/172`, `sql/229` | site, todo dia (03) | — | ✅ | DEC-259, DEC-325, DEC-417 |
| 7.37 | Aviso à Maria | O lead, o aceite, o teste ao vivo e o pedido de demonstração avisam a Maria por uma fila com reenvio; o lead novo vai sempre que a chave dela existir (`sql/123`) | gatilhos do `sql/122` e `sql/123`, workflow 44 | todo minuto | — | 🟢 (ligado; o lead novo vai sempre que a chave da Maria existir, e, desde o `sql/191`, quem criou a conta e parou em "Sobre a clínica" ou em "Conectar o WhatsApp" também avisa a Maria, pelo `onboarding.parado`) | DEC-260, DEC-261, DEC-348 |
| 7.38 | Lead novo ao Jean | Quem conta é a Maria, no WhatsApp. O contato que não chega a ela em 10 minutos vai pelo e-mail de emergência; sem ela configurada, vai um e-mail por lead, com os dados | 44; 01; workflows 41, 20 e 40 (Resend) | na hora | — | 🟢 | DEC-261, DEC-520 |
| 7.39 | Chat da Maria no site | O botão do canto abre a janela do chat, com o título "RXSync" e a linha "Atendimento automatizado" (o aviso de IA), sem o nome da Maria nem "assistente virtual" (DEC-291): a dúvida, o nome e o WhatsApp, sem caixa (a base legal é o pedido do titular, LGPD art. 7º, V; no lugar da caixa, "Vamos continuar pelo WhatsApp."); as frases fixas são neutras, sem elogio à pergunta ("Recebi. Para onde eu mando a resposta?"; DEC-292); a resposta chega no WhatsApp, pela fila do 44; enquanto pergunta o estado, só "Abrindo o chat…", sem campo para escrever, e sem o "sim" pergunta de novo a cada abertura; fora do ar (o estado diz "não" ou não responde em 5 segundos; a fila parada, desde a DEC-293, só com 2 pedidos esperando a entrega há mais de 10 minutos ou 1 há mais de 30, entre os das últimas 2 horas, e aí o 44 avisa em Alertas uma vez por hora, sem dado pessoal, com o tipo "Chat do site fora do ar", DEC-294), a janela mostra "Abrir o formulário de contato", que leva ao formulário de demonstração da página inicial (o 41; nas páginas com `data-chat-fora`, numa aba nova); se o estado muda entre abrir e enviar, o pedido é gravado, vai a Vendas e um e-mail sem dado pessoal ao Jean; até 3 por WhatsApp por hora e 30 por hora no total (DEC-268), com o aviso ao Jean no primeiro barrado de cada hora, em Central › Avisos, no aparelho e por e-mail (DEC-269), o campo-isca; o pedido do chat vira lead (na Central, "Pediu resposta"; "Aceitou o WhatsApp" só com a caixa); a dúvida sai quando a Maria recebe (30 dias se for à equipe) e o pedido em 6 meses | `assets/chat-maria.js` (site), workflows 45, 44 e 03, `sql/125` a `sql/127`, `sql/143` a `sql/145` | site | — | ✅ (ligado do lado da RXSync no `sql/144`, o último PR da ordem do Merge da DEC-291, depois de a Maria ler a base legal) | DEC-266, DEC-268, DEC-269, DEC-291, DEC-292, DEC-293, DEC-294 |
| 7.40 | Actions econômicas e testes do dia | A conferência leve em todo PR; os testes pesados só quando o PR mexe no que eles testam e depois da leve; o push novo cancela a rodada velha; todos os testes uma vez por dia na `main` quando houve Merge; a falha (aqui ou no site) vira Issue com P2 | `conferir.yml` (aqui e no `rxsync-website`), `aviso-testes.yml` | PR, 6h17 e 6h27, 9h17 | — | ✅ | ADR 0016 |
| 7.41 | A pessoa que saiu da Maria | Quando a pessoa responde "pare" à Maria ou o Jean manda esquecê-la, a Maria avisa a RXSync (`POST /webhook/maria/saida`, o `pessoa.saiu`), que confere a chave e os campos, acha a pessoa pelo código, para de mandar à Maria os avisos dela (pelo código e pelo telefone, guardado só como um código com o segredo do banco), tira da fila o que ainda ia e apaga o que ela deixou até a hora da saída, menos o de quem tem contrato. Se o aviso chega atrasado e ela já voltou pelo site, o de depois fica, só com o dono | workflow 46, `sql/134`, `sql/274`, `sql/307` | Maria | — | ✅ (a chave existe, a mesma do 48; nenhum pedido chegou até 29/12/2026) | DEC-278 |
| 7.42 | Os avisos das clínicas clientes à Maria | Quando a implantação para, o teste acaba, o WhatsApp cai ou volta, a clínica vai ao ar, faz o primeiro pagamento, cancela, para de usar ou atrasa a mensalidade, a RXSync põe o aviso na fila da Maria, sempre sobre o responsável pela conta (nunca a assistente nem paciente), um por ocorrência, para ela acompanhar pelo WhatsApp | gatilhos do `cadastro`, da `estado_workflows` e da `conta_exclusoes`; 31; 44; `sql/135`, `sql/248` | Maria | — | ✅ (ligado o `onboarding.parado` (`sql/191`: o teste parado no 3º dia, o pago parado no máximo 3 vezes por clínica e o "conectar") e o `cliente.pagou` (`sql/249`: só para ela parar), e a queda, a volta, o fim do teste e o go-live (`sql/251`); o cancelamento, a parada aos 14 dias e a mensalidade em atraso (`sql/256`), com a cobrança e a retenção ligadas na Maria desde 23/12/2026) | DEC-279, DEC-348, DEC-441, DEC-447, DEC-449, DEC-455 |
| 7.43 | Quem parou o cadastro no meio | É com a Maria, pelo WhatsApp: a conta criada que não conectou o WhatsApp vai a ela uma vez (`onboarding.parado`, conectar; ligado no `sql/191`, DEC-348). O e-mail saiu sem nunca ter sido ligado (DEC-528) | workflow 47, `sql/153`, `sql/191`, `sql/305` | quem começou o cadastro | — | ✅ | DEC-303, DEC-348, DEC-528 |
| 7.44 | O lead atualizado pela Maria | A Maria conta o que fez com cada lead (escreveu, a pessoa respondeu, pediu o link, criou o teste, sem interesse) pelo `POST /webhook/maria/lead` (o `lead.atualizado`); a RXSync grava só o estado e a hora, leva o lead a "Em conversa" ou "Não quis" e a Central mostra no item, no lead e na linha do tempo | workflow 48, `sql/182`, 04 (`rx_central_leads`) | Maria, Jean | — | 🔘 (a entrada ligada pelo `sql/185`; o envio liga na Maria pelo "liga rxsync.lead") | DEC-341 |
| 7.45 | A leitura do orquestrador | O orquestrador consulta o banco sozinho pelo conector "n8n RXSync (leitura)" do app do Claude, com o login do n8n: o estado de uma clínica, o WhatsApp, os testes abertos, as falhas abertas, os leads, os cadastros parados, o dicionário e a consulta livre (só SELECT); só leitura, sem os segredos, sem máscara (decisão do Jean); cada consulta fica no registro (a consulta sem os números longos e quantas linhas voltaram, nunca o resultado; 30 dias) e o limite é de 30 consultas por hora, somando as ferramentas: passou disso, a ferramenta diz que o limite da hora acabou e não lê; o SQL que cria tabela, acrescenta coluna (com ou sem a palavra `COLUMN`) ou renomeia coluna termina com `SELECT rx_leitura_liberar();` (o `verificar.mjs` acusa, DEC-355 e DEC-359) | workflow 07 (e o 03, que apaga o registro), `sql/194`, `sql/199` | o orquestrador pergunta | Anthropic (o app do Claude do Jean) | ✅ | DEC-353, DEC-355, DEC-357, DEC-359, DEC-556 |
| 7.46 | O estado para a Maria | A Maria pergunta à RXSync o estado de uma clínica ou de um lead que ela já conhece, antes de agir, pelo `POST /webhook/maria/estado`: se é cliente ou lead e a etapa em código fixo (DEC-463); quando a agenda volta, se a clínica está fechada (DEC-489); da clínica, a etapa, o plano, o fim do teste, o WhatsApp, no ar desde, a cobrança (só em dia ou atrasada há N dias, nunca o valor), o cancelamento e há quantos dias chegou a última mensagem; do lead, a etapa, o que a Maria registrou, se tem conta e se parou. Só leitura, com uma chave separada da de escrita, sem paciente nem contato, 60 por minuto, registro de 90 dias sem a resposta | workflow 49, `sql/225`, `sql/260` (e o 03, que apaga o registro) | Maria | — | ✅ (`maria_estado` a SIM pelo `sql/227`; a Maria pergunta quando o Jean ligar o `rxsync.estado`) | DEC-410, DEC-413, DEC-415, DEC-463 |
| 7.47 | Ensaio dos modelos da IA | À mão, antes de trocar o modelo da assistente: a prova fixa (40 conversas inteiras, só com o Claude, DEC-589) ou a comparação: o de hoje e o novo do Claude nas mesmas 28 conversas inventadas, com o pedido igual ao do 08; notas às cegas, custo, erros da API e o veredito pelo critério escrito, no resumo da execução; teto de gasto por rodada | `ensaio-ia.yml`, `scripts/ia_prova.mjs`, `scripts/ia_comparar.mjs` | Jean (Actions) | — | 🟡 (espera os dois segredos do repositório) | DEC-432 |
| 7.48 | O aviso do e-mail da AVX | O que chega no `sac@` e no `privacidade@` da AVX (e o de pessoa nas outras caixas dela) vira um aviso em Central › Avisos (Suporte), só com a caixa e o domínio de quem mandou; o que parece golpe diz isso; um por caixa a cada 30 minutos, juntando | workflow 41 | na hora; a cada 10 minutos, os que esperaram | — | 🟢 | DEC-445 |
| 7.49 | O CRM dos leads com a Maria | A Maria registra a pessoa, o que aconteceu, a ação que adiou e o preço combinado (`POST /webhook/maria/crm`), lê as ações dela que vencem e confere os dois lados (`POST /webhook/maria/crm/agenda`); recebe o que o Jean ou o site mudaram; o "pare" apaga dos dois lados. Quem ela procurou entra desde a Política v43 | workflows 42, 43, 44 e 46, `sql/273`, `sql/274`; o contrato `docs/api/rxsync-maria.v1.json` | Maria | — | ✅ (as chaves `crm_maria` e `crm_procurados`, ligadas pelo `sql/276`; nada chega antes de o Jean ligar o lado da Maria) | DEC-485, DEC-486, DEC-487, DEC-496 |

### 8. Enterprise (plano Enterprise da RXSync)

| # | Funcionalidade | O que faz | Onde | Quem | Plano | Situação | DEC · Issue |
|---|---|---|---|---|---|---|---|
| 8.01 | API para extensões | `paciente_consultar`, 28 ações de agenda e configurações pelo 24, mensagens | 26 `/api` (Bearer `rx_…`) · `rx_api_autorizar`; o 26 → 24 com o código de uso único (DEC-148) | sistema da clínica | Enterprise | ✅ (nenhum sistema ligado hoje: o painel do Projeto 2 saiu com a DEC-221) | DEC-031, DEC-139, DEC-148 |
| 8.02 | Chaves da API | Até 2 por clínica, só o SHA-256, 60/min e 5.000/dia | Central (a `editar_chaves_api`, ligada desde 15/10/2026) ou o terminal do Postgres | Jean | Enterprise | 🔘 | DEC-031 |
| 8.03 | Registro de uso | `api_uso`, 90 dias | 26 | — | Enterprise | ✅ | DEC-051 |
| 8.04 | Avisos de eventos | Agendou, remarcou, cancelou, encaminhado, mensagem da equipe, resultado de envio, paciente juntado/excluído; assinados (HMAC) | gatilho de `agendamentos` → `avisos_saida` → 27 | sistema da clínica | Enterprise (e a interna) | 🔘 (destino ligado) | DEC-032, DEC-039 |
| 8.05 | Receptor de teste | Só da clínica interna | 27 `/avisos-teste` | Jean | — | ✅ | — |
| 8.06 | Envio de mensagens pedido pela API | 8h–20h, intervalo, só quem já conversou, nunca quem saiu | 26 `mensagem_*` → `api_envios` → 28 → Chatwoot | sistema da clínica | Enterprise | 🔘 | DEC-033 |
| 8.07 | Destino dos avisos | Definir e desligar | Central (a `editar_avisos_eventos`, ligada desde 15/10/2026) ou o terminal do Postgres | Jean | Enterprise | 🔘 | DEC-032 |
| 8.08 | Documentação da API | `docs/api.md` | — | — | Enterprise | ✅ (a Central cria; sem ela, o terminal do Postgres) | **N-16** (corrigido em 22/10) |

### 9. Integrações externas

| # | Serviço | Para quê | Onde | Credencial / autenticação | Situação | DEC · Issue |
|---|---|---|---|---|---|---|
| 9.01 | Asaas da RXSync | Clientes, assinaturas, taxa, avisos de pagamento, foto, fila da Central | 24, 25, 30, 31 | "Asaas" (25 nós); webhook com "Asaas webhook" (cabeçalho) | 🟡 produção (DEC-388); o aviso de pagamento se prova no primeiro pagamento de verdade | DEC-064, DEC-120, DEC-388 |
| 9.02 | Asaas da clínica | Link por consulta, aviso de pagamento | 32 (lista fechada de 6 chamadas) | chave da clínica cifrada no banco; aviso com token por clínica (`?c=`) | 🔘 | DEC-092 · #94 |
| 9.03 | Chatwoot | Caixas, conversas, notas, relatórios, o chat de teste da clínica (`teste.html`; o widget do site saiu, DEC-288) | 10, 11, 13, 14, 23, 24, 25, 28, 31 | "Chatwoot - Bot", "Chatwoot - Admin", `chatwoot_token` no banco; webhook assinado | ✅ | DEC-019, DEC-046, DEC-119 · #94 |
| 9.04 | Evolution API | Instâncias, QR, estado, avisos pelo WhatsApp da clínica | 05, 10, 12, 13, 23, 25, 31 | chave geral "Evolution API", só nos nós que chamam a Evolution (nunca como senha de webhook nem de aviso, DEC-296) | ✅ | DEC-296 |
| 9.05 | OpenAI | O áudio (`gpt-transcribe`, DEC-434) e os documentos (`gpt-6-luna`, DEC-435) | 10 | "OpenAI account" | ✅ | DEC-075, DEC-606 |
| 9.06 | Resend | E-mails (comprovante, links, avisos, códigos do painel; no visual da P12 desde a entrega 5, DEC-156: 600 px, Arial, o logo `assets/email/rxsync-email.png`, botão em tabela, `sql/064` para os do banco; o endereço do painel é `rxsync.com.br/painel/` desde o `sql/065`, S14) e e-mail recebido (lido no Resend; o aviso interno leva só "Chegou e-mail de alguém @dominio", DEC-154) | 20 a 25, 29, 30, 31, 04, 01; webhook `/email-recebido` | credencial "Resend"; o webhook confere a assinatura svix no banco (DEC-138; recusa depois do J-40) | ✅ / 🟡 | DEC-138 |
| 9.07 | Mensageiro antigo dos avisos | ~~Avisos internos por categoria e o código da Central~~: saiu no PR 8 da #225 (DEC-184); a credencial já saiu do n8n; o Jean apaga os robôs (M5) | — | — | ❌ (saiu) | DEC-184, DEC-186 |
| 9.08 | Reservio | Agenda externa | 12 | token da clínica cifrado no banco | 🔘 | DEC-100, DEC-116 · #94 |
| 9.09 | Google (Analytics) | Medição do site | site | — (com aceite) | ✅ | DEC-112 |
| 9.10 | ~~Google Maps (busca)~~ | Saiu (DEC-224); o Jean apaga a credencial no n8n | — | — | — | DEC-224 |
| 9.11 | Google (Perfil da Empresa) | Só o link de avaliação da clínica vai ao paciente | 10, 14 | — | 🔘 | DEC-026 |
| 9.12 | GitHub | Pages do site, Actions, OIDC do 00 | Actions, 00 | `DEPLOY_TOKEN`, `GITHUB_TOKEN`, OIDC | ✅ | DEC-060, DEC-106 · #94 |
| 9.13 | BrasilAPI | CEP e CNPJ na contratação | navegador | — | ✅ (na lista de fornecedores da Política v18) | #104 |
| 9.14 | sslip.io | Nome do n8n | DNS | — | ✅ (terceiro, na lista da Política v18) | DEC-052 · #104 |
| 9.15 | Hostinger / Dokploy | Servidor do n8n, Postgres, Chatwoot, Evolution | — | — | 🟡 (backup do banco a cada 2 dias, DEC-511; São Paulo, conferido na #105; TLS 1.2 e 1.3, nota A no SSL Labs em 27/10/2026, T-6) | #105, DEC-158, DEC-169 |

---

## Comunicações entre os ambientes

```mermaid
flowchart LR
  subgraph PUB[Navegador]
    V([Visitante]) --> SITE[Site<br/>index, preços, contratar, guias]
    C([Clínica: dono e equipe]) --> PAI[Painel<br/>/painel/]
    J([Jean]) --> CEN[Central<br/>central/]
  end
  P([Paciente]) --> WA[WhatsApp] --> EVO[Evolution] <--> CW[Chatwoot]
  CW -- "/chatwoot (HMAC no banco)" --> N10[10 IA]
  SITE -- "/mini-teste-*, /formulario-site,<br/>/cadastro, /chat-maria<br/>(cabeçalho de origem)" --> N8N{{n8n}}
  PAI -- "/painel-entrada, /autoedicao, /assistente-dono,<br/>/integracao-agenda, /pagamento-clinica, /conectar<br/>(sessão x-rxsync-painel)" --> N8N
  CEN -- "/central (sessão x-rxsync-sessao)" --> N04[04 Central]
  N04 --> N06[06 Assistente]
  N8N <--> PG[(Postgres)]
  N04 <--> PG
  N10 --> PG
  N8N --> OAI[OpenAI]
  N8N --> ANT[Anthropic]
  N8N <--> MAR[Maria, pela API dela:<br/>avisos, CRM e estado]
  N8N --> RS[Resend]
  RS -- "/email-recebido (assinado, DEC-138)" --> N8N
  N8N <--> ASA[Asaas RXSync]
  ASA -- "/asaas (cabeçalho)" --> N8N
  N8N <--> ASC[Asaas da clínica]
  ASC -- "/asaas-clinica?c= (token no banco)" --> N8N
  N8N <--> RES[Reservio]
  N8N --> TG[Central › Avisos]
  N8N --> EVO
  GH[GitHub Actions] -- "/aplicar-sql (token + OIDC),<br/>/notificar-github (token)" --> N8N
  ENT([Sistema da clínica Enterprise]) -- "/api (Bearer)" --> N8N
  N8N -- "avisos assinados HMAC" --> ENT
```

**Dados pessoais:** 🟥 de paciente · 🟧 de cliente/contato da RXSync · 🟨 técnico (IP, aparelho) · ⬜ nenhum.

| # | De onde | Para onde | Endereço | Autenticação | Que dados passam | Se falhar |
|---|---|---|---|---|---|---|
| C-01 | Paciente (WhatsApp) | Evolution → Chatwoot | instância da clínica | WhatsApp | 🟥 mensagens, áudio, foto, telefone | a mensagem fica no WhatsApp da clínica; a equipe vê no celular |
| C-02 | Chatwoot | 10 | `POST /webhook/chatwoot` | HMAC do Chatwoot conferido no banco (em `recusar` desde 24/10/2026; no modo observar, só conta) | 🟥 mensagem, contato, conversa | 200 sempre; no modo recusar, para e avisa 1×/dia; se o banco cair no "Assinatura vale?", a mensagem segue sem a conferência (N-06, DEC-142) |
| C-03 | 10 (ferramentas da IA) | 10 e 12 | "Ferramenta da IA" do 10 e "Quando chamado (24 ou IA do 10)" do 12 (Call n8n Workflow Tool, DEC-296) | por dentro do n8n, sem senha; só o 10 (e o 24, no 12) pode chamar | 🟥 nome, telefone, motivo, nota | a IA diz que a equipe não foi avisada e passa o telefone (DEC-123) |
| C-04 | 10 (áudio, foto e PDF); a conversa pelo 08 (C-49) | OpenAI | API | chave "OpenAI account" | 🟥 áudio, foto, PDF | o 01 avisa; o paciente fica sem resposta da IA e a clínica recebe o "Precisa de você" (DEC-493) |
| C-05 | 10, 11, 13, 14, 28 | Chatwoot | API | "Chatwoot - Bot"/"Admin" | 🟥 respostas, lembretes, ofertas, recados | lembrete: 3 tentativas; resto: o 01 avisa |
| C-06 | 10, 12, 13, 23 | Evolution | API | chave geral | 🟥 aviso à equipe (nome, telefone, motivo), resumo do dia; ⬜ estado | Central › Avisos (Alertas) |
| C-07 | 10, 24 | 32 (sub-workflow) | executar workflow | só o 10 e o 24 podem chamar | ⬜ id da consulta (o 32 relê no banco) | o link fixo sai assim mesmo |
| C-08 | 32 | Asaas da clínica | 6 chamadas fixas | chave da clínica (decifrada no banco) | ⬜ valor, data, código da consulta | o erro fica na consulta; nada é cobrado |
| C-09 | Asaas da clínica | 32 | `POST /asaas-clinica?c=` | token por clínica (resumo no banco) | ⬜ id do pagamento | 401 / 503 (o Asaas manda de novo) |
| C-10 | Visitante | 40 | `/mini-teste-iniciar`, `/mini-teste-mensagem` | cabeçalho `x-rxsync-origem` + CORS (não prova nada, W-07) + limites | 🟧 nome, WhatsApp, conversa | devolve a mensagem gasta; teto do dia avisa |
| C-11 | 40 | Anthropic | API | a do 08 (C-49) | 🟧 conversa do teste | idem |
| C-12 | 40 | 02 (Vendas) | executar workflow (DEC-296) | por dentro do n8n, sem senha | ⬜ só especialidade, origem e se agendou (DEC-134) | o 02 grava na Central › Avisos; se o 02 falhar, o 01 avisa por e-mail (DEC-184) |
| C-13 | Visitante | 41 | `/formulario-site` | cabeçalho + CORS | 🟧 nome, clínica, e-mail, WhatsApp | aviso "não foi guardado" |
| C-14 | Resend | 41 | `/email-recebido` | assinatura svix no banco (fica em observar: a recusa foi abandonada, DEC-160) | 🟧 corpo do e-mail recebido (a Central › Avisos recebe só o aviso e o domínio do remetente, N-34, DEC-154) | responde 200 sempre; aviso 1 vez por dia |
| C-15 | ~~Site da AVX~~ | — | — | — | — | saiu (DEC-229): o formulário da AVX fala com o n8n dela |
| C-16 | Visitante | 20 | `/cadastro` | cabeçalho + CORS + armadilha + 15 s | 🟧 CPF/CNPJ, endereço, e-mail, telefone, aceite | a página mostra erro; nada gravado |
| C-17 | Dono, pelo 24 | 30 | `/cobrar-agora` | cabeçalho + aceite há até 15 min | ⬜ cliente_id | o relógio de 15 min cobra depois |
| C-18 | ~~Visitante~~ | ~~30~~ | ~~`/link-pagamento`~~ | saiu na DEC-473 | — | — |
| C-19 | 30, 31, 24, 25 | Asaas RXSync | API (produção desde o `sql/205`, DEC-388; o endereço só pela `rx_asaas_api`, sem reserva do sandbox: sem ele, nenhuma chamada sai, DEC-391) | "Asaas" | 🟧 nome, CPF/CNPJ, e-mail, valores | aviso em Financeiro; o 31 repete o cancelamento; sem o endereço do banco, nada vai ao Asaas: no 24, o salvar grava o cadastro sem o e-mail de cobrança no Asaas (a falha da clínica fecha quando o próximo salvar dela o leva ao Asaas, `sql/208`), e o que chamaria o Asaas no Plano e pagamento para com erro, como o pedido da fila do 31, e o 01 avisa na Central; no 25, no 30 e na rotina do dia do 31, só os itens do Asaas ficam para a próxima rodada e a falha vai aos avisos de falha da Central (DEC-391) |
| C-20 | Asaas RXSync | 30 | `/asaas` | headerAuth ("Asaas webhook") | 🟧 pagamento | 200 só depois de gravar (o Asaas manda de novo) |
| C-21 | 04 (banco) | 31 → Asaas | `central_pedidos_asaas` | — (fila) | 🟧 | pedido "falhou" + Central › Avisos |
| C-22 | ~~Navegador (link do e-mail)~~ | ~~22~~ | ~~`/onboarding`~~ | saiu na DEC-472 (o 22 e o caminho dele) | — | — |
| C-23 | Navegador / painel | 23 | `/conectar` | `token_conexao` (7 dias) ou sessão do painel | ⬜ QR (só na tela) | "Este link venceu" |
| C-24 | 23, 25, 31 | Evolution, Chatwoot | API | chave geral, "Chatwoot - Admin" | ⬜ criar/apagar instância e caixas | Alertas |
| C-25 | Painel | 29 | `/painel-entrada` | e-mail + senha + código; depois a sessão | 🟨 IP, navegador; 🟧 e-mail | bloqueio por IP; o código não sai: cancela |
| C-26 | Painel | 24, 12, 13, 32, 23 | `/autoedicao`… | sessão `x-rxsync-painel` (só ela, DEC-212) + `rx_painel_pode` | 🟥 agenda e pacientes; 🟧 cadastro | `entrar: true` → volta para a entrada |
| C-27 | 13 | 24 | `/autoedicao` | a sessão de quem conversa (pelo WhatsApp: um código de uso único pedido ao banco, preso à clínica e ao dono, DEC-148) | 🟥 | "entre de novo" |
| C-28 | 13 | 13 | "Ferramenta do assistente" (por dentro do n8n; a entrada pela internet saiu, DEC-148) | só o próprio 13 pode chamar (`callerIds`) | 🟥 | a ferramenta devolve o erro ao assistente |
| C-29 | 13, pelo 08 (C-49) | Anthropic | API | as do 08 | 🟥 agenda, pacientes lidos | aviso Alertas |
| C-30 | 12 | Reservio | API | token cifrado no banco | 🟥 nome, telefone, horário | integração "erro" + Alertas |
| C-31 | `conta-excluir.html` | 29 | `/painel-entrada` | link de 24 h (só o SHA-256 no banco) | 🟨 IP, navegador | conta como tentativa errada |
| C-32 | ~~Médico convidado~~ | ~~43~~ | ~~`/demonstracao`~~ | saiu com a demonstração por link (DEC-214) | — | — |
| C-33 | 41, 20… (os "Notificar (assunto)") | 02 | executar workflow (DEC-296) | por dentro do n8n, sem senha (a chave da Evolution saiu dos avisos) | 🟧 clínica (sem paciente nem mini teste desde o `sql/059`, DEC-134) | se o 02 falhar, o 01 avisa por e-mail (DEC-184) |
| C-34 | Qualquer falha | 01 | gatilho de erro | n8n | ⬜ workflow, nó, o tipo do erro e o motivo de uma lista fechada, DEC-552 (a mensagem só do "Parar com erro", com e-mails e números mascarados) | `central_falhas` e o aviso pelo 02; a falha do próprio 02, por e-mail (DEC-184) |
| C-35 | Central | 04 | `/central` | sessão `x-rxsync-sessao` (senha + código ou aparelho lembrado) + nível no banco | 🟧 dados de clientes; 🟨 IP | "o banco não respondeu" + Central › Avisos |
| C-36 | ~~04~~ | ~~mensageiro antigo~~ | — | — | — | saiu no PR 8 da #225: o código vai ao e-mail de cadastro (DEC-186) e o aviso de entrada vai a Avisos (DEC-184) |
| C-37 | 04 | 06 e 31 | executar workflow | `callerPolicy` do mesmo dono (`workflowsFromSameOwner`) | ⬜ só o número do pedido (06) ou da clínica (31) | a tela mostra o erro |
| C-38 | 04 | Resend | API | "Resend" | 🟧 e-mail à clínica | Central › Avisos + "o e-mail não saiu" |
| C-39 | 06, pelo 08 (C-49) | Anthropic | API | as do 08 | 🟧 o que a Central leu, mascarado (sem e-mail nem números longos, DEC-145) | a pergunta termina com erro; o aviso leva só o tipo |
| C-40 | 03, 25, 31 | Chatwoot | API | `chatwoot_token` no banco | ⬜ apagar contatos de quem saiu (DEC-149; as conversas do chat do site saíram com ele, DEC-288, e a caixa do site, em 12/12/2026, DEC-358) | aviso em Sistema ou Clientes; tenta no dia seguinte |
| C-41 | 31 | Chatwoot → Resend | API | `chatwoot_token`; "Resend" | 🟥 as conversas da clínica, no fim do contrato (DEC-131) | o envio fica "falhou" na Central + Central › Avisos |
| C-39 | 05 | Evolution | `connectionState` | chave geral | ⬜ | — |
| C-41 | Action "Publicar" | 00 | `/aplicar-sql` | token + prova OIDC | ⬜ SQL | publicação vermelha |
| C-42 | Actions | 02 | `/notificar-github` | token | ⬜ | — |
| C-43 | ~~50~~ | ~~busca~~ | — | — | — | saiu com a prospecção (DEC-224) |
| C-44 | ~~51, 52~~ | ~~Evolution~~ | — | — | — | saiu com a prospecção (DEC-224) |
| C-45 | ~~Evolution~~ | ~~52~~ | — | — | — | saiu com a prospecção (DEC-224) |
| C-46 | ~~52, 53~~ | ~~OpenAI~~ | — | — | — | saiu com a prospecção (DEC-224) |
| C-47 | Sistema Enterprise | 26 | `/api` | Bearer `rx_…` (SHA-256 no banco) + plano + limites | 🟥 pacientes e consultas | 401/403/429 |
| C-48 | 27 | Sistema Enterprise | endereço `https` da clínica | HMAC-SHA256 | 🟥 código do paciente, motivo, mensagem da equipe | 6 novas tentativas; Alertas |
| C-49 | 08, 09 | Anthropic | API | "API do Claude (RXSync)" (tipo `anthropicApi` do n8n) | 🟥 conversa, agenda e pacientes lidos (DEC-321) | sem crédito ou chave recusada: a IA para, com aviso, e a equipe da clínica é chamada; outro erro: aquela mensagem vai ao outro modelo do Claude, aviso uma vez por dia (DEC-606) |

**Rotinas (sem endereço):** 03 às 3h13; 31 às 8h10 e a cada 15 min; 05 a cada
10 min; 25 de hora em hora; 11, 14 e 21 a cada 10 min; 23 (go-live e vigia) a cada 5 min; 12 a cada 2 min; 13, 30
e 32 a cada 15 min; 27 e 28 a cada minuto; 09 de hora em hora (só chama o Claude com a reserva ligada).

---

## Pontos de atenção (o que está fora de ordem)

Comparei o catálogo com os Termos v6, a Política v18, o site, o mapa e as Issues. Cada item diz se já tem Issue.

### A. Prometido e não existe

| # | O quê | Onde está prometido | Hoje | Issue | Prioridade |
|---|---|---|---|---|---|
| A1 | ~~Backup diário, cifrado, fora do servidor, 7 dias~~ | Termos, Anexo II item 7 (a Política v18 já não prometia) | sem backup diário; promessa retirada na v7 (DEC-151) | #100 (P1), #101 (N-07) | promessa retirada |
| A2 | ~~Bases sem exposição à rede pública, produção separada de testes, termo de confidencialidade~~ | Termos, Anexo II item 7 (a Política v18 não promete mais) | Postgres sem porta aberta (conferido em 22/10, #105); a produção separada saiu na v7 (DEC-151); termo de confidencialidade: hoje só o Jean trata os dados, e o modelo está em `docs/lgpd/termo-confidencialidade.md` (DEC-169) | #101 (fechada) | feito |
| A3 | ~~"Suspensão do Assistente Virtual" pelo painel~~ | Termos, Anexo I item 1 | o 29 pausa e retoma (PR 1 de 22/10, DEC-136); o botão e a faixa no site (`rxsync` #76) | **N-11** (#183) | feito |
| A4 | **[anotação]** **Chat do site apagado "depois de responder"** | Política, seção 8 (conversas do chat do site) | o 03 apagava as conversas da caixa do site 180 dias depois da última mensagem (PR 1 de 22/10, DEC-134); desde a DEC-288, o chat do site no Chatwoot saiu, com o nó e o prazo (Política v38) | **N-12** (#158, fechada) | feito no sistema |
| A5 | ~~Conversas enviadas a pedido no fim do contrato~~ | Termos 19.2; Política, seção 8 | Central + 31 (PR 1 de 22/10, DEC-131) | #67 | feito |
| A6 | **[anotação]** Follow-up de orçamentos; integração com sistema de gestão por API | Anexo I, item 3 ("em implantação") | não existem (declarado; não exigível, 3.1) | — | — (declarado) |
| A7 | **[anotação]** Minimização antes de mandar histórico à IA "para a base de conhecimento" | Anexo II, item 8 | não existe essa rotina (também não existe o envio de histórico para base) | — (#101 fechada, DEC-169) | — (nada a fazer enquanto não houver envio) |
| A8 | **[anotação]** "Profissional responsável pela conta", treinamento e ajustes finos | Anexo I, item 1 | fora do sistema (é o Jean) | — | — |
| A9 | **[anotação]** Mudar as perguntas frequentes (FAQ) depois do onboarding | o onboarding pede a FAQ e o plano do novo front decidiu que ela é editável pelo painel (decisão 10) | feito no `sql/076` (3.63, #203 lote 2) | — | — |

### B. Existe e não está prometido nem declarado

| # | O quê | Onde | O que falta | Issue | Prioridade |
|---|---|---|---|---|---|
| B1 | ~~Política v17 cita o "Quero conversar"~~ | Política, seções 3, 3.2 e 8 | saiu na v18 (`rxsync` #76) | **N-13** (#158) | feito |
| B2 | ~~Dados do paciente no aviso interno (12) e do mini teste (40)~~ | 12, 40 | tirados (PR 1 de 22/10, DEC-134) | #158 (S-01, W-02) | feito |
| B4 | ~~`pacientes_exclusoes` sem prazo~~ | banco | 5 anos depois do fim do contrato (PR 1 de 22/10, DEC-134); a v18 diz | #158 (S-07) | feito no sistema |
| B5 | ~~Datalog do antigo cliente Enterprise sem prazo~~ | 42, `demo_*` | prazo de 90 dias e IP resumido (PR 1 de 22/10, DEC-134); aviso na demo e Política v18 (`rxsync` #76) | #99 | feito |
| B6 | ~~Equipe removida e convite vencido para sempre~~ | `painel_usuarios` | 30 e 7 dias (PR 1 de 22/10, DEC-134) | #158 (N-03) | feito |
| B7 | ~~Formulário da AVX dentro da RXSync~~ | — | — | saiu (DEC-229) | — |
| B8 | ~~A IA da Central vai mandar dados de clientes à OpenAI~~ | workflow 06 (PR 3) | declarada na Política v18, seções 3, 5, 6 e 8 (DEC-144) | #89 | feito |

### C. Endereço sem autenticação ou com autenticação fraca

| # | Endereço | Problema | Issue | Prioridade |
|---|---|---|---|---|
| C1 | ~~`/email-recebido` (41) sem autenticação~~ | assinatura svix conferida no banco (PR 1 de 22/10, DEC-138), em observar; a recusa (J-40) foi abandonada (DEC-160) | — | feito no sistema |
| C2 | ~~`/notificar`, `/acionar-equipe`, `/avaliacao`, `/agenda-reservio` com a chave geral da Evolution como senha~~ | saíram: os avisos e as ferramentas da IA vão por dentro do n8n, sem webhook e sem senha (DEC-296; o `/assistente-dono-acao` já tinha saído, DEC-148) | #94 | feito |
| C3 | **[risco aceito, DEC-161]** `/aplicar-sql`, `/notificar-github` | o mesmo `DEPLOY_TOKEN`; fica assim, sem separar nem trocar agora (a porta do SQL exige a prova do GitHub, DEC-106 e DEC-161) | — | risco aceito |
| C4 | **[anotação]** (quem protege são os limites no banco, `sql/059`; a DEC-050 era do registro da demonstração, que saiu com a DEC-221) `x-rxsync-origem` em todos os webhooks do site | é público; não prova nada | #161 (W-07) | P3 |
| C5 | ~~`/chatwoot` ainda em `observar`~~ | `recusar` desde 24/10/2026 (J-02b); conferir em 25/10 que as clínicas seguem atendidas (J-02c) | #167 (J-02b, J-02c) | feito |
| C6 | ~~Painel pelo link de antes, com `?t=`~~ | feito no `sql/100` (DEC-212) e no `sql/101` (DEC-213): só a sessão abre o painel, e a página do painel antigo saiu | #268 | feito |
| C7 | ~~`/link-pagamento` (30) com CORS `*`~~ (só o site desde o PR 1 de 22/10, DEC-139; o caminho saiu na DEC-473) | os outros webhooks do site aceitam só `rxsync.com.br`; este aceita qualquer origem. Precisa do `cliente_id` (sequencial) e do e-mail, então o risco é baixo | **N-15** (#160) | P4 |
| C8 | ~~`/demonstracao` (43)~~ | saiu com a demonstração por link | DEC-214 | — |
| C9 | ~~`/formulario-avx`~~ | — | saiu (DEC-229) | — |

### D. Funcionalidade sem tela, tela sem função, botão que não faz nada

| # | O quê | Situação | Issue | Prioridade |
|---|---|---|---|---|
| D1 | **[anotação]** `pesquisa_nota_minima` sem campo no painel | decisão D3 (fica) | — | — |
| D2 | ~~Registro das ações do painel sem tela~~ | Conta › Pessoas › Acessos recentes e, na Central, ficha › Acessos recentes (PR 1 de 22/10, DEC-136; nomes do painel novo, DEC-156) | **N-14** (#184) | feito |
| D3 | ~~Exportar as conversas~~ | Central › Clientes › (a clínica) › Ações, "Enviar conversas" (DEC-131; o botão no `rxsync` #76) | #67 | feito |
| D4 | ~~"Baixar meus dados" some nos 15 dias depois do cancelamento~~ | o 29 abre só para baixar e sair (DEC-131; a tela reduzida no `rxsync` #76, N-18) | #67 (N-05) | feito |
| D5 | **[anotação]** Depoimentos da página inicial | escondidos de propósito | — | — |
| D6 | **[anotação]** `central_aparelhos` e as funções do Face ID | as funções saíram no `sql/104`; a tabela, no `sql/290` (DEC-513) | — | P4 |
| D7 | ~~`rx_planilha_*`~~ | saíram no `sql/104` | — | — |
| D8 | **[anotação]** O `docs/api.md` e a jornada 13 do mapa mandam criar a chave da API à mão, no banco | a Central já cria (chave `editar_chaves_api`) | **N-16** (corrigido neste PR) | P4 |
| D9 | **[anotação]** O `assinatura_cancelar` do 24 | só responde "atualize a página" | DEC-114 (de propósito) | — |
| D10 | **[anotação]** O `conexao_pedir` do 24 depois do go-live | recusado | DEC-097 (de propósito) | — |

### E. Outros desencontros

| # | O quê | Issue | Prioridade |
|---|---|---|---|
| E1 | ~~Asaas no sandbox~~ (a produção desde o `sql/205`, DEC-388) | #66 | feito |
| E2 | ~~Os avisos internos em Markdown sem escape caem~~ | #179 (fechada) | feito |
| E3 | **[risco aceito, DEC-140]** Regras em dois lugares (validação 24 × `rx_central_validar`, feriado, Dinheiro × 31, adaptador do Reservio ×2) | #82 | P4 |
| E4 | **[anotação]** (histórico) O índice da #89 dizia que o pacote 4a usa o `sql/055`; o 055, o 056 e o 057 já foram usados (DEC-124, DEC-125). O próximo livre é o **058** | **N-17** (#89) | P4 (documento) |
| E5 | **[anotação]** (histórico) O README do mapa dizia 30 workflows, 90 tabelas e 279 funções | corrigido no PR de 22/10 | — |
| E6 | **[anotação]** O CLAUDE.md citava errado quem usa a chave geral da Evolution (N-09) | corrigido no PR de 22/10 | — |

### Achados novos (N-11 a N-17), com a prioridade

| ID | Prior. | Onde | O que acontece | Prova | Vai para |
|---|---|---|---|---|---|
| **N-11** (#183, corrigido em 22/10/2026) | **[anotação]** **P2** | Termos v6, Anexo I item 1 × painel | Os Termos dizem que o painel serve para "suspensão do Assistente Virtual". O painel não tem botão de pausar (o Porteiro do 24 não tem ação para isso; o `ativo` só muda pela Central, pelo 25 e pelo 31). A pausa a pedido (8.4) existe só na Central, com a chave `editar_situacao` (ligada desde 03/11/2026) | 24 "Porteiro" (lista de 51 ações); o painel da época sem "pausar"; `situacao_pausar` (`sql/029`) | #183 (dono e equipe pausam e retomam, com registro de quem fez) |
| **N-12** (corrigido em 22/10/2026) | **[anotação]** P3 | Política v17, seção 8 × Chatwoot da RXSync | "Conversas do chat do site: pelo tempo necessário para responder; depois apagamos ou anonimizamos". Nenhuma rotina apaga as conversas do widget | 03 não toca no Chatwoot; nenhuma chamada de apagar conversa da caixa do site | #158 (prazo de 180 dias na v18; o 03 apaga) |
| ~~**N-13**~~ | P4 | ~~Política v17, seções 3, 3.2 e 8~~ | Resolvido: a demonstração por link saiu da Política na v23 (DEC-214) | — | — |
| **N-14** (corrigido em 22/10/2026) | **[anotação]** P4 | `painel_registro` | Quem entrou no painel e o que fez está guardado, mas ninguém vê: nem o dono (tela "Acessos recentes") nem a Central | `painel.md`, "Registro das ações" | #184 |
| **N-15** (corrigido em 22/10/2026) | **[anotação]** P4 | 30 "Link de pagamento" | CORS `allowedOrigins: "*"`; todos os outros webhooks do site aceitam só `rxsync.com.br` | nó "Link de pagamento" | #160 |
| **N-16** | **[anotação]** P4 | `docs/api.md`, `jornadas.md` (13) | Mandam criar a chave da API e o destino dos avisos à mão, no banco; a Central faz isso desde o `sql/029` | Porteiro do 04 (`chave_api_criar`, `aviso_destino_definir`) | corrigido no PR de 22/10 |
| **N-17** | **[anotação]** P4 | Índice da #89 | O pacote 4a cita o `sql/055`, que já é da DEC-124; os próximos SQL começam no 058 | `ls sql/` | #89 (corrigido) |

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-616](../decisoes.md#dec-616) · A Política v50 (1.12)
- [DEC-514](../decisoes.md#dec-514) · A página do anúncio saiu e leva à página inicial (1.26)
- [DEC-442](../decisoes.md#dec-442) · Os 9 textos aprovados e a configuração no teste no conhecimento da Maria (7.35)
- [DEC-358](../decisoes.md#dec-358) · A caixa do site apagada no Chatwoot (12/12/2026): o que sobrou do chat antigo saiu dos comentários e dos mapas; o chat do site é o da Maria (7.39) e o chat de teste da clínica fica (C-40)
- [DEC-355](../decisoes.md#dec-355) · O número conectado é sempre o da clínica, antes e depois do go-live, e sem a sessão do painel nunca é dono no 23; a tabela nova entra na leitura; o `SECURITY DEFINER` depois do corpo (3.57, 7.45)
- [DEC-359](../decisoes.md#dec-359) · O dono é avisado uma vez quando o ciclo do go-live desconecta outro número; o conferidor pega o `ADD x tipo` sem `COLUMN` (3.57, 7.45)
- [DEC-353](../decisoes.md#dec-353) · A leitura do orquestrador (7.45)
- [DEC-357](../decisoes.md#dec-357) · O registro e o limite de 30 por hora da leitura do orquestrador (7.45)
- [DEC-008](../decisoes.md#dec-008) · Todo PR que muda um fluxo atualiza o mapa
- [DEC-063](../decisoes.md#dec-063) · Recursos por clínica: o plano + liberações (rx_recursos); Enterprise não se libera
- [DEC-102](../decisoes.md#dec-102) · Plano numa regra só (rx_plano): vazio ou desconhecido é Essencial
- [DEC-118](../decisoes.md#dec-118) · Auditorias em `docs/auditorias/`, Issues por grupo e cruzamento depois de cada pacote
- [DEC-130](../decisoes.md#dec-130) · Catálogo de funcionalidades no mapa, atualizado em todo PR
- [DEC-144](../decisoes.md#dec-144) · Política v18 também declara a IA da Central, tira o backup da seção 8 e cita o recebimento de e-mails
- [DEC-145](../decisoes.md#dec-145) · IA da Central: o banco conduz a conversa e roda as ferramentas, filtro do "nunca" na leitura e na proposta, nada muda sem o Confirmar
- [DEC-146](../decisoes.md#dec-146) · Análise › Métricas: as 8 métricas, o MRR com o anual à vista dividido por 12 e o "Custo de IA" (desde a DEC-224, só o do assistente da Central)
- [DEC-147](../decisoes.md#dec-147) · Ficha da clínica: a pausa feita pelo painel e os envios das conversas
- [DEC-154](../decisoes.md#dec-154) · E-mail recebido: o aviso interno leva só o aviso e o domínio do remetente; o e-mail se lê no Resend (substituída por DEC-184)
- [DEC-150](../decisoes.md#dec-150) · Termos v7 no banco antes do site: a chave `termos_v7` (nível 3, data gravada uma vez) e as duas regras (contrato novo × quem já é cliente)
- [DEC-151](../decisoes.md#dec-151) · Política v19 e Termos v7: sem promessa de backup diário nem de atualização periódica
- [DEC-152](../decisoes.md#dec-152) · CSP em todas as páginas do site; estilos livres só no chat e nos Termos v1 a v6; a demonstração do antigo cliente Enterprise fica de fora
- [DEC-153](../decisoes.md#dec-153) · O projeto do antigo cliente Enterprise não muda mais (o repositório vai ser excluído) (substituída por DEC-221)
- [DEC-156](../decisoes.md#dec-156) · Rebranding do front: painel novo em `/painel/`, o Âncora como sistema único, 9 PRs em 5 entregas e nada novo no servidor
- [DEC-157](../decisoes.md#dec-157) · A assistente se apresenta pela frase da clínica; sem texto fixo de emergência (o S6 não será feito)
- [DEC-158](../decisoes.md#dec-158) · Backup do banco: manual, feito pelo Jean
- [DEC-159](../decisoes.md#dec-159) · Link antigo do painel (`?t=`): excluído de vez num PR, sem desligar a chave antes
- [DEC-160](../decisoes.md#dec-160) · Resend: a recusa do `/email-recebido` foi abandonada; o 41 fica em `observar`
- [DEC-161](../decisoes.md#dec-161) · Credenciais (#94): chave da cifra no banco, `DEPLOY_TOKEN` como está; a seção 4 fica para depois
- [DEC-164](../decisoes.md#dec-164) · Taxa de implantação de R$ 999 mantida e explicada no site
- [DEC-165](../decisoes.md#dec-165) · Plano Gestão: o selo continua "Recomendado"
- [DEC-172](../decisoes.md#dec-172) · Guias do site: um PR por guia, fonte em Markdown, montador, rascunho, endereço fixo e nenhum JavaScript
- [DEC-166](../decisoes.md#dec-166) · Teste grátis: libera tudo do Gestão e segue a jornada da P5
- [DEC-167](../decisoes.md#dec-167) · Jurídico sem advogado: cada ponto pelo caminho mais cuidadoso que o código já cumpre
- [DEC-168](../decisoes.md#dec-168) · Cadastro da clínica: 5 anos depois do fim, saem os dados pessoais; ficam o código, as datas, o plano e os aceites
- [DEC-169](../decisoes.md#dec-169) · Promessas de segurança (#101): TLS e OpenAI com prova; termo de confidencialidade pronto; a #101 fecha
- [DEC-170](../decisoes.md#dec-170) · Desmarcar "vista" e desfazer o cancelamento pelo painel, só com o horário livre e no futuro; nenhuma mensagem ao paciente
- [DEC-171](../decisoes.md#dec-171) · "Atendendo só no teste" ao abrir o painel e "Precisam de você" em Hoje (pedido de pessoa e urgência), com prazo de 30 dias
- [DEC-190](../decisoes.md#dec-190) · Excluir e marcar clínicas pela Central, o e-mail de entrada do dono e a origem da campanha (a origem saiu com a DEC-224)
- [DEC-191](../decisoes.md#dec-191) · A árvore nova da Central, o tour por tarefa, o Consent Mode básico, os eventos recomendados e a página do anúncio
- [DEC-197](../decisoes.md#dec-197) · "Ajustes da agenda"; "Como a clínica recebe" com o link de cada tipo; token e ID do negócio juntos no Reservio; a lista de plataformas
- [DEC-199](../decisoes.md#dec-199) · A página do painel (/painel-da-clinica/)
- [DEC-200](../decisoes.md#dec-200) · A página do painel integrada como os guias
- [DEC-201](../decisoes.md#dec-201) · A seção do painel na página inicial
- [DEC-202](../decisoes.md#dec-202) · A moldura de celular, os preços com espaço fixo, os planos mais curtos e os ícones
- [DEC-203](../decisoes.md#dec-203) · A moldura comum e a escala dos celulares, o "R$" fixo no painel e a entrada igual no painel e na Central
- [DEC-212](../decisoes.md#dec-212) · O fim do link do painel com token (`?t=`)
- [DEC-213](../decisoes.md#dec-213) · O painel antigo sai por inteiro (a página de passagem, o aviso do `?t=` e as assinaturas antigas das funções)
- [DEC-221](../decisoes.md#dec-221) · O projeto do antigo cliente Enterprise sai por inteiro; o plano Enterprise e a API ficam
- [DEC-223](../decisoes.md#dec-223) · Pix fora do Asaas sem atraso nem suspensão (`pagamento_fora_asaas`, `sql/108`; vencimento todo dia 15) e o WhatsApp que cai: faixa no painel e e-mail à clínica
- [DEC-226](../decisoes.md#dec-226) · O Pix combinado fora do Asaas marcado e desmarcado pela Central (ficha › Cobrança, nível 3, `sql/111`)
- [DEC-224](../decisoes.md#dec-224) · A prospecção saiu (1.11, 6.39 a 6.48, 7.10 a 7.14, 7.25, 9.10, C-43 a C-46); o "Custo de IA (assistente da Central)" com o preço da OpenAI em 2 chaves e a ação `custo_ia_preco_salvar`; Política v26
- [DEC-237](../decisoes.md#dec-237) · Os Termos v10 (a BrasilAPI, o sslip.io e o Reservio no Anexo II); a chave `termos_v10` (`sql/115`); um e-mail só com a v9
- [DEC-276](../decisoes.md#dec-276) · Os Termos v11 e a Política v29 (1.13 e 3.05): a versão única da DEC-262, sem a retomada; a chave `termos_v11` (`sql/132`)
- [DEC-289](../decisoes.md#dec-289) · O fechamento: 1.09, 2.01, 2.04 a 2.06 e 2.19 a 2.21 no estado de depois do CP-3; a 2.20 (a caixa de novidades) fica para depois; a `rx_retomada_reservar` saiu (4.20, `sql/141`)
- [DEC-286](../decisoes.md#dec-286) · Os Termos v12 (1.13 e 3.05): o contratar novo como ele é (a resposta à Q-CP3-10); a chave `termos_v12` (`sql/139`)
- [DEC-288](../decisoes.md#dec-288) · Sai a 1.10 (o chat de suporte pelo Chatwoot): o chat do site é só o da Maria (7.39); a Política v38 (1.12)
- [DEC-501](../decisoes.md#dec-501) · O aviso de 30 dias dos Termos é do Jean, à mão (1.13 e 3.05a)
- [DEC-290](../decisoes.md#dec-290) · Os Termos sem chave (1.13, 3.05 e 3.05a): a versão nova vale sozinha e o aviso de 30 dias sai pelo 25 (o envio automático, desligado pela DEC-501)
- [DEC-291](../decisoes.md#dec-291) · O chat do site (7.39): ligado do lado da RXSync (`sql/144`, por último), sem a caixa (`sql/143`, "Pediu resposta" na Central), sem o nome da Maria na janela, sem o atalho para o chat da equipe e, fora do ar, o formulário de contato
- [DEC-292](../decisoes.md#dec-292) · O chat do site (7.39): as frases fixas neutras ("Recebi." no lugar de "Boa pergunta.", sem o "Claro." e o aviso do limite sem promessa)
- [DEC-507](../decisoes.md#dec-507) · O chat do site (7.39): o pedido de uma pessoa fala em "a equipe da RXSync"
- [DEC-296](../decisoes.md#dec-296) · Os avisos internos (7.03, 9.04, C-12, C-33): os "Notificar (assunto)" chamam o 02 por dentro do n8n, sem webhook e sem senha
- [DEC-293](../decisoes.md#dec-293) · O chat do site (7.39): só fora do ar com a fila parada de verdade, e o alarme em Alertas uma vez por hora (`sql/145`, o 44)
- [DEC-294](../decisoes.md#dec-294) · O chat do site (7.39): o alarme da queda com o tipo próprio na Central (`chat_fora`, "Chat do site fora do ar")
- [DEC-279](../decisoes.md#dec-279) · Os avisos das clínicas clientes à Maria (7.42); hoje, ligados
- [DEC-280](../decisoes.md#dec-280) · O cadastro progressivo no servidor (2.22 a 2.24 e 3.01a), à espera da tela do CP-3
- [DEC-282](../decisoes.md#dec-282) · A conversa natural da assistente (4.02a), o arquivo sem anunciar limitação (4.04) e a retomada fora do 10 (4.20)
- [DEC-307](../decisoes.md#dec-307) · A apresentação em cada conversa nova, o cumprimento sem "Entendi", nunca a mesma frase (4.02a) e o detalhe novo no mesmo pedido da equipe (4.18)
- [DEC-283](../decisoes.md#dec-283) · O pagar do cadastro progressivo (3.56a), antes do CP-3
- [DEC-285](../decisoes.md#dec-285) · O contratar só cria a conta (2.22, 2.23) e o primeiro acesso do painel (2.24, 2.25, 3.01a); a Política v30 (`sql/138`)
- [DEC-472](../decisoes.md#dec-472) · Sai o workflow 22, do formulário antigo (2.09, 2.09a, C-22)
- [DEC-301](../decisoes.md#dec-301) · O CP-5 do cadastro progressivo: o cadastro antigo no primeiro acesso (2.25), o responsável técnico no mínimo (2.24), o próximo passo em contexto (2.25a); o formulário de implantação e o `conectar.html` saem (2.09, 2.09a, 2.10)
- [DEC-302](../decisoes.md#dec-302) · O resumo do contrato antes de pagar (3.56a) e os 7 dias para desistir, por escolha da RXSync (2.15a), sem citar o CDC
- [DEC-287](../decisoes.md#dec-287) · O desenho do programa de indicação (2.26), para o Jean aprovar; o código só depois do ok
- [DEC-297](../decisoes.md#dec-297) · O programa de indicação (2.26) aprovado, com as respostas às Q-IND-1 a Q-IND-19; a parte 1 (o banco e a Central, `sql/147`); ligada pelo `sql/236`
- [DEC-298](../decisoes.md#dec-298) · O programa de indicação (2.26), parte 2: os 15% e o mês grátis no 30 e no 31 (`sql/148`); ligada pelo `sql/236`
- [DEC-299](../decisoes.md#dec-299) · O programa de indicação (2.26), parte 3: o criar a conta, o pagar, o painel e o contratar (`sql/149`); os Termos v13 (1.13) e a Política v32 (1.12)
- [DEC-455](../decisoes.md#dec-455) · Os avisos do pós-venda à Maria (7.42), `sql/256`
- [DEC-454](../decisoes.md#dec-454) · O programa de indicação (2.26), parte 5: o e-mail a quem ganhou o mês grátis (`sql/255`)
- [DEC-428](../decisoes.md#dec-428) · O programa de indicação (2.26): o Jean tira uma clínica do programa no caso de abuso (`sql/237`)
- [DEC-427](../decisoes.md#dec-427) · O programa de indicação (2.26) ligado: a chave `indicacao_ligada` a SIM (`sql/236`) e a linha dos 15% no contratar
- [DEC-309](../decisoes.md#dec-309) · A medição do cache de prompt da OpenAI no mini teste (1.02) e na IA da Central (6.61), sem mudar o que o modelo vê
- [DEC-606](../decisoes.md#dec-606) · A reserva do Claude é outro modelo do Claude (4.02, 4.02b, 9.05, C-04, C-49)
- [DEC-607](../decisoes.md#dec-607) · O mini teste do site no Claude Haiku 5.5, e a Política v51 (1.02, 1.12, C-11)
- [DEC-321](../decisoes.md#dec-321) · A IA no Claude, com a OpenAI de reserva (4.02, 4.02b, 9.05, C-49): o 08, o 09, as chaves por etapa e a `ia_uso`
- [DEC-332](../decisoes.md#dec-332) · Todas as clínicas no Claude com a `ia_claude_todas`, sem esperar os Termos v14 (`sql/178`); a OpenAI segue de reserva
- [DEC-322](../decisoes.md#dec-322) · O aceite dos Termos v14 por WhatsApp, confirmado pelo Jean (3.05b, `sql/169`)
- [DEC-326](../decisoes.md#dec-326) · O assistente de gestão num balão e no painel em todos os planos (3.59, 3.61, 3.61a, 4.23 e a seção 5, com o "Desfazer")
- [DEC-498](../decisoes.md#dec-498) · No WhatsApp, o assistente de gestão só responde quando é chamado pelo nome (3.59, 4.23, 5.11)
- [DEC-470](../decisoes.md#dec-470) · O número certo das consultas lembradas e a lista "Sem lembrete" (3.11, 3.13, 3.54)
- [DEC-329](../decisoes.md#dec-329) · A consulta sem telefone também pela planilha, "Sem telefone" em Hoje e na Agenda, o lembrete quando o telefone chega (3.11, 3.13, 3.32)
- [DEC-328](../decisoes.md#dec-328) · A importação da agenda aceita o arquivo .ics (3.32)
- [DEC-330](../decisoes.md#dec-330) · O resumo do teste grátis diário ou semanal, por clínica, pela Central (2.13)
- [DEC-363](../decisoes.md#dec-363) · O arrastar para remarcar na Agenda (3.14a), aprovado com as 5 respostas do Jean; o código depois
- [DEC-366](../decisoes.md#dec-366) · Arrastar para remarcar (3.14a): o servidor (o 24 e o `sql/200`): os livres, a prévia do texto e o aviso ao paciente
- [DEC-369](../decisoes.md#dec-369) · Arrastar para remarcar (3.14a), concluída: o painel (o arrastar, a janela, o "Desfazer" e a folha "Remarcar" com os horários livres)
- [DEC-392](../decisoes.md#dec-392) · Liberar um recurso durante o teste grátis: a liberação fica marcada e vale sozinha quando a clínica fica num plano sem o recurso
- [DEC-429](../decisoes.md#dec-429) · O custo da IA em reais, mostrar e avisar (`sql/239`): Métricas com o custo de toda a IA do 08, cada provedor pelo seu preço (dólar por milhão de tokens por modelo e o `ia_dolar`), e o aviso `ia_custo_mes` quando o mês passa de R$ 300, uma vez por mês; nada é cortado
- [DEC-475](../decisoes.md#dec-475) · O teste ao vivo (1.02) com uma clínica de exemplo só e o nome e o WhatsApp pedidos na conversa
- [DEC-430](../decisoes.md#dec-430) · O custo da IA sem nada de fora (`sql/240`): o áudio e o documento do 10, o mini teste do 40 e a volta da reserva do 09 gravam na `ia_uso` pela `rx_ia_uso_registrar`; o Whisper pelo preço por minuto (`audio_segundos`)
- [DEC-435](../decisoes.md#dec-435) · A leitura de foto e PDF dos pacientes no `gpt-6-luna` (`sql/244`); se ela falhar, o atendimento segue e a pessoa recebe resposta
- [DEC-434](../decisoes.md#dec-434) · O áudio dos pacientes no `gpt-transcribe` (`sql/243`), com o preço por minuto e a duração lida no arquivo pelo "Medir o áudio"
- [DEC-436](../decisoes.md#dec-436) · O paciente não fica sem resposta quando o áudio não vira texto (o arquivo não baixa, ou a OpenAI recusa ou demora: o 10 continua), e o documento ilegível também avisa a equipe pelo "Precisa de você"
- [DEC-512](../decisoes.md#dec-512) · A cópia do banco num contêiner próprio, pelo Compose (7.34)
- [DEC-511](../decisoes.md#dec-511) · A cópia do banco a cada 2 dias (7.34)
- [DEC-580](../decisoes.md#dec-580) · A conversa de teste antes de conectar e o que se escreve guardado (2.25c)
- [DEC-579](../decisoes.md#dec-579) · Conectar o WhatsApp antes de lançar a agenda, com a marcação desligada (2.25b)
- [DEC-561](../decisoes.md#dec-561) · Os Termos v20 e a Política v48 (1.12, 1.13)
- [DEC-539](../decisoes.md#dec-539) · A Política v47 (1.12)
- [DEC-534](../decisoes.md#dec-534) · A Política v46 (1.12)
- [DEC-528](../decisoes.md#dec-528) · Quem parou o cadastro é com a Maria: o e-mail saiu (7.43) e a Política v45 (1.12)
- [DEC-494](../decisoes.md#dec-494) · Os Termos v19 e a Política v44 (1.12, 1.13) e a cópia semanal da VPS (7.34)
- [DEC-493](../decisoes.md#dec-493) · A mensagem que a IA não conseguiu responder abre o "Precisa de você" e avisa a clínica (`sql/283`)
- [DEC-437](../decisoes.md#dec-437) · O segundo arquivo ou áudio que a assistente não leu (`sql/245`): com o "Precisa de você" já resolvido, abre outro e avisa; a pessoa recebe resposta de novo, menos nos arquivos em sequência; e a falha em série da leitura (3 seguidas) avisa a RXSync na Central, uma vez por dia
