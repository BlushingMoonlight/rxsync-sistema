# Página inicial (landing page) contra a pesquisa (26/10/2026)

**Pedido do Jean:** conferir se a página inicial do site (`index.html` do `rxsync`) segue o que as pesquisas
recomendam para converter o visitante (médico, no celular, com pouco tempo e desconfiado de IA), e corrigir tudo num
lote só.

**Pesquisas usadas** (no `docs/front/plano.md`):
- **P7** (landing page e planos);
- **P8** (SEO), a parte do site;
- **P9** (CFM e LGPD), a parte do site;
- **P6** (concorrência), o que destacar e o que nunca prometer.

**O que ficou de fora:**
- infraestrutura nova, DNS e n8n;
- as decisões que são do Jean (lista no fim).

**Base:** `rxsync` d55c237 e `rxsync-sistema` 630d58c.

**Como medi:**
- O Chrome e o motor do Safari (Playwright), com 390 × 844 px e o site servido localmente.
- No Chrome, a rede foi simulada como um 4G lento (150 ms, 1,6 Mbit/s) e o processador 4 vezes mais lento, como num
  celular médio.
- O "comprimido" é o tamanho com gzip, que é o que o GitHub Pages entrega.
- O Google Analytics e o chat ficaram bloqueados no teste: só carregam depois do aceite ou do toque.

## Começo: como a página estava

### 1. A primeira tela no celular (390 px)

| Medida | Antes | Depois | O que a P7 pede |
| --- | --- | --- | --- |
| Chamadas na primeira tela | 3 botões: "Começar grátis" no topo, "Começar 7 dias grátis" e "Conversar com a assistente agora" | 1 botão ("Testar 7 dias grátis, sem cartão") e o link para a demonstração ("Ou converse com a assistente agora") | uma chamada só, e o teste da assistente logo abaixo |
| O que aparece | o selo, o título, 6 linhas de texto, os 2 botões, o "sem cartão", e o aviso de cookies cobrindo o 2º botão | o selo, o título, 5 linhas de texto, o botão, o link, e o aviso de cookies mais baixo (140 px, eram 170) | título de resultado, para quem é e o botão de teste |
| Onde começa o teste da assistente | a 1.746 px (2 telas abaixo, depois do celular ilustrativo) | a 1.102 px | logo abaixo do topo |
| Tempo até carregar (Chrome, 4G lento) | 1,9 s (2,9 s com a tela de densidade 2) | 1,7 s | abaixo de 3 s |
| Maior conteúdo na tela (LCP, Chrome) | 0,71 s | 0,59 s | — |
| Tempo até carregar (Safari, sem limite de rede) | 0,46 s | 0,39 s | — |
| Peso da página | 289 KB (157 KB comprimido), 10 arquivos | 259 KB (123 KB comprimido), 8 arquivos | quanto menor, melhor |
| Altura da página | 21.961 px (26 telas) | 20.634 px | "Tirar: textos longos" |

**Por que pesou menos:** a página usava os pesos 700 e 800 das letras, e o navegador baixava duas fontes a mais (Inter e
Figtree 700, 36 KB). Pela P12, o peso máximo é 600.

O HTML ficou 5 KB maior, por causa da tabela de comparação e do estilo novo.

### 2. Seção por seção, contra a "Ordem recomendada" da P7

| Seção (ordem antiga) | Decisão | Por quê (pesquisa) |
| --- | --- | --- |
| Topo (título, texto, 2 botões, celular ilustrativo) | **encurtar** | P7: a primeira tela leva 57% da atenção; tirar "mais de uma chamada na primeira tela" e "textos longos". O título já é de resultado ("Sua clínica responde e marca consultas no WhatsApp…") e fica. No celular, o celular ilustrativo sai (ele empurrava a demonstração de verdade para baixo; a P7 prefere a demonstração interativa, a conversão subiu de 1,1% para 1,8% entre quem interagiu com a demonstração, no estudo da HockeyStack). |
| Faixa de fatos (24 horas, áudio, agenda, equipe) | **mudar** para faixa de confiança | P7, item 2: LGPD e a passagem para a equipe. Saem "áudio" e "agenda", que já aparecem nas seções seguintes. Fica sem "quantas clínicas usam", porque não há número real para mostrar (P9: nada que não se prove). |
| Teste da assistente (mini teste) | **manter** | P7, item 1: a demonstração logo abaixo do topo. Subiu 644 px. |
| O problema | **manter** | P7, item 3: o problema em poucas frases. Os dois números (Meta/BCG e BMJ) são de terceiros, com a fonte, e não prometem resultado da RXSync (DEC-111). |
| Calculadora | **mudar de lugar**: logo depois do problema | Ela mede o problema; antes ficava entre a segurança e os planos, onde a P7 põe a segurança encostada nos planos. |
| Como funciona (3 passos) | **manter** | P7, item 4. |
| O que a assistente faz | **manter** | O que ela faz, curto, em cartões; a P6 pede destacar lista de espera e link de pagamento (já estão). |
| Para você (o dono) | **mudar de lugar**: antes da "Equipe no controle" | Para a "Equipe no controle" ficar ao lado da segurança, como pede o item 6 da P7 ("Segurança e controle"). |
| Equipe no controle | **mudar de lugar**: logo antes da segurança | P7, item 6. |
| Segurança e regras da saúde | **manter**, com uma frase corrigida | P7, item 6; P9 (ver abaixo). |
| Planos | **mudar** (ver a seção 3) | P7, "Planos". |
| Depoimentos (escondidos) | **manter escondidos** | P9: depoimento de médico só depois do advogado. |
| Perguntas frequentes | **manter**, com duas respostas corrigidas | P7, item 8; P8, ação 4. |
| Chamada final e o pedido de demonstração | **manter** | P7, item 9. |

**Faltam** (não dá para pôr sem o Jean):
- o número de clínicas que usam, na faixa de confiança (só com um número real);
- os depoimentos (advogado).

**A lista "Tirar" da P7:**
- carrossel e fotos de banco de imagens: não há;
- janela que abre sozinha: só o aviso de cookies, que é obrigatório (LGPD), e ficou menor;
- chat que pula sozinho: não há (o chat só abre no toque, DEC-112);
- mais de uma chamada na primeira tela: corrigido;
- página acima de 3 s: não está.

### 3. Os planos

| Ponto da P7 | Antes | Depois |
| --- | --- | --- |
| Três planos, Enterprise sem preço com "Falar com a gente" | sim ("Sob consulta", "Falar com a equipe") | igual |
| Gestão em destaque | sim, com a fita "Recomendado" (não diz "Mais escolhido") | igual; "Mais escolhido" é decisão do Jean (fim) |
| No celular, o plano em destaque primeiro | não (Essencial primeiro) | o Gestão aparece primeiro no celular e no iPad em pé; no computador, a ordem continua Essencial, Gestão, Enterprise |
| Mensal como padrão, anual com "2 meses grátis" | sim ("até 2 meses grátis": o anual à vista é 10 vezes o mensal; o anual em 12x não é) | igual |
| Comparação curta (6 a 8 linhas) abaixo dos cartões | não havia; cada cartão tinha 6 a 13 linhas de lista | tabela de 8 linhas abaixo dos cartões; a lista completa de cada plano fica em "Ver tudo o que inclui" |
| "Sem cartão" | sim | sim, também no botão do topo |
| Preços do `precos_oficiais.json` | sim (o `verificar_site.mjs` confere) | sim |

### 4. As frases contra a P9

**Procurei, no texto da página e nos dados estruturados:** "melhor", "garante", "100%", "aprova", "nunca erra", "substitui", "tria", "analisa exames", "API oficial", "sem risco", "reduz" e "mais escolhido".

| Onde | Frase | Situação |
| --- | --- | --- |
| Perguntas › "Serve para dentista…?" (texto e dados estruturados) | "…e **você aprova tudo o que ela responde**" | **errada** (a IA responde sozinha; P7 e P9). Agora: "Você define o que ela responde, e ela passa para a equipe quando o paciente pede uma pessoa." |
| Perguntas › "A assistente segue as regras do CFM?" | "**Sim.** Ela se identifica como virtual…" | **exagerada**: a P9 diz que a assistente "quase" cumpre (falta dizer "inteligência artificial" e oferecer uma pessoa na primeira mensagem; é o S6 da #203). Agora: "Ela foi feita para elas: se apresenta na primeira mensagem como atendimento automatizado…", com a classificação de baixo risco e a lembrança de que o que a clínica divulga é responsabilidade do médico. |
| Segurança › "Pronta para a Resolução CFM nº 2.454/2026" | "…pede que o paciente saiba que fala com uma IA: a assistente avisa na primeira mensagem." | **ajustada** ao que ela diz de fato: "…saiba que não fala com uma pessoa: a assistente avisa na primeira mensagem que é um atendimento automatizado." |
| Perguntas › "Posso perder o meu número?" | conta que a conexão não é a oficial | **certa** (P6: nunca "API oficial" nem "sem risco") |
| Problema › "25% menos faltas" | número de uma revisão da BMJ sobre lembretes por mensagem, com a fonte | **fica** (DEC-111: números de terceiros fiéis à fonte; não é promessa da RXSync). A P6 proíbe prometer "reduz X% das faltas" como resultado do produto, e a frase não faz isso. |
| "melhor", "garante", "100%", "substitui", "tria", "analisa exames" | — | não aparecem no texto que o visitante lê. "Melhor" só aparece no diálogo de exemplo ("Qual fica melhor?") e "substitui" na frase "Ela não substitui um serviço de emergência", que é um aviso |

Os depoimentos continuam escondidos.

### 5. Dá para medir a conversão hoje?

**Em parte, sem ferramenta nova:**
- **Visitas e cliques:** o Google Analytics já recebe a visita, os cliques em cada chamada (`iniciar_teste`, com a
  origem: topo, hero, mini_teste, como_funciona, final, menu_mobile e os planos), o mini teste (`mini_teste_inicio`,
  `mini_teste_mensagem`, `mini_teste_agendou`), o formulário (`generate_lead`), a calculadora, a troca de ciclo e a
  rolagem. Na contratação: `teste_registrado`, `contratacao_registrada` e `link_pagamento_exibido`.

  **Limite:** desde a DEC-112, o Google Analytics só carrega para quem toca em "Aceitar". Quem escolhe "Só os
  necessários" não é contado, então as taxas valem só entre quem aceitou.
- **Testes criados:** o servidor conta tudo, sem depender do aceite.
  - A Central, em Análise › Crescimento, mostra os mini testes e os pedidos de demonstração (30 e 90 dias).
  - O funil mostra as contratações e os testes grátis (`cadastro.modalidade = teste`).
- **O que não dá:** juntar a visita com o teste criado na mesma pessoa (o `cadastro` não guarda a origem do clique, só
  o `?ref=` da prospecção) e fazer teste A/B (a P7 sugere, um por vez). Os dois precisariam de algo novo. Fica anotado,
  sem instalar nada.

## Meio: o que mudou (PR único no `rxsync`)

**Topo:**
- o texto encurtou e diz que ela passa para a equipe quando o paciente pede uma pessoa;
- um botão só, "Testar 7 dias grátis, sem cartão" (o texto que a P7 sugere);
- o "Conversar com a assistente" virou um link para a demonstração;
- o "Começar grátis" do alto só aparece no celular depois que o botão do título sai da tela;
- no celular, o celular ilustrativo sai (fica no iPad e no computador).

**Faixa de confiança:** 24 horas; passa para a equipe quando o paciente pede uma pessoa; LGPD (os dados são da clínica);
só o administrativo.

**Ordem:** a calculadora foi para depois do problema, e "Para você" para antes de "Equipe no controle", que fica logo
antes da segurança e dos planos. Os fundos (branco e cinza) foram reorganizados.

**Planos:**
- o Gestão aparece primeiro no celular;
- tabela de comparação com 8 linhas;
- as listas completas ficam em "Ver tudo o que inclui".

**Frases:** as 3 da tabela acima, no texto e nos dados estruturados.

**Letras:** nenhum peso acima de 600 (P12). Menos 2 fontes baixadas.

**Aviso de cookies:** mais baixo no celular, com o mesmo texto. O arquivo é o `assets/css/consentimento.css`, usado
pelo site todo.

**Fotos de antes e depois no celular:**
- primeira tela: `docs/front/fotos/landing-390-primeira-tela.png`;
- planos: `docs/front/fotos/landing-390-planos.png`.

**Conferido:**
- `verificar_site.mjs`: tudo certo (inclui os preços);
- os 29 testes de tela no Chrome;
- no Safari, os testes da página inicial (`index_csp`, `site_identidade`, `consentimento_token`);
- os dados estruturados continuam um JSON válido.

## Fim: decisões do Jean (com a recomendação)

1. **"Mais escolhido" no Gestão.** A P7 diz: só se for verdade. Hoje são poucas clínicas, e não há número que prove.
   **Recomendação:** manter "Recomendado" até haver pelo menos 10 clínicas pagantes com a maioria no Gestão; a Central
   (Clientes) mostra o plano de cada clínica.
2. **Liberar tudo durante o teste.** Hoje o teste usa o plano escolhido. A P7 sugere liberar tudo e avisar no fim o que
   o plano escolhido não inclui. Isso precisa de servidor (os recursos vêm da `rx_recursos`).
   **Recomendação:** sim, porque a clínica sente o Gestão antes de decidir e o Essencial não perde nada. Mas só junto
   com a "jornada do teste grátis" da #203 (seção 4), que mexe nos mesmos workflows (22, 23 e 25).
3. **Depoimentos.** Escondidos até o advogado (P9).
   **Recomendação:** quando houver, sóbrios, sobre agenda e tempo da equipe, sem resultado clínico, com autorização por
   escrito. Primeiro de uma secretária ou gestora, não de um médico (a Resolução 2.336 pega o médico).

**Anotado na #203, sem Issue nova:**
- o número de clínicas na faixa de confiança, quando houver um real;
- medir a conversão de ponta a ponta (a origem do clique no `cadastro`, que é servidor);
- o primeiro teste A/B da P7 (a posição da demonstração), que precisa de uma ferramenta ou de um jeito de sortear sem
  ferramenta nova;
- a página "IA no WhatsApp e as regras do CFM e da LGPD" (P8, item 6), que é conteúdo novo.
